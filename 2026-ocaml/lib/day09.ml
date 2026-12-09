(* --- Day 9: Peaceful Parlor ---
 * https://adventofcode.com/2026/day/9
 *)

(* traces connect in exactly two directions; directions 0=U 1=D 2=L 3=R.
 * part 1 deduction per damaged tile: a shape is possible when both of its
 * directions face in-bounds non-obstruction tiles and any *known* neighbor
 * it points at connects back; neighbors that definitely connect to the tile
 * must be among the shape's directions. a unique surviving shape is forced. *)

let dirs_of = function
  | '|' -> [| 0; 1 |] (* U D *)
  | '-' -> [| 2; 3 |] (* L R *)
  | 'F' -> [| 1; 3 |] (* D R *)
  | '7' -> [| 1; 2 |] (* D L *)
  | 'L' -> [| 0; 3 |] (* U R *)
  | 'J' -> [| 0; 2 |] (* U L *)
  | _ -> [||]

let shapes = [ '|'; '-'; 'F'; '7'; 'L'; 'J' ]
let delta = [| (-1, 0); (1, 0); (0, -1); (0, 1) |]

(* the direction opposite [d]: U<->D, L<->R *)
let opp d = if d < 2 then 1 - d else 5 - d

let base_time = function
  | '|' -> 2
  | '-' -> 3
  | 'F' -> 5
  | '7' -> 7
  | 'L' -> 11
  | 'J' -> 13
  | _ -> 0

let deduce (g : char array array) : unit =
  let r = Array.length g and c = Array.length g.(0) in
  let known_connects rr cc d =
    rr >= 0 && rr < r && cc >= 0 && cc < c && Array.mem d (dirs_of g.(rr).(cc))
  in
  let changed = ref true in
  while !changed do
    changed := false;
    for i = 0 to r - 1 do
      for j = 0 to c - 1 do
        if g.(i).(j) = '.' then begin
          let definite = Array.make 4 false in
          let candidates = ref [] in
          List.iter
            (fun shape ->
              let ds = dirs_of shape in
              let ok = ref true in
              Array.iter
                (fun d ->
                  if !ok then begin
                    let nr, nc = (i + fst delta.(d), j + snd delta.(d)) in
                    if
                      nr < 0 || nr >= r || nc < 0 || nc >= c
                      || g.(nr).(nc) = '#'
                    then ok := false
                    else if known_connects nr nc (opp d) then
                      definite.(d) <- true
                    else if g.(nr).(nc) <> '.' then
                      ok := false (* known, no connect back *)
                  end)
                ds;
              if !ok then candidates := shape :: !candidates)
            shapes;
          let valid =
            List.filter
              (fun s ->
                (* every definitely-connected direction must be one of [s]'s *)
                Array.for_all
                  (fun d -> (not definite.(d)) || Array.mem d (dirs_of s))
                  [| 0; 1; 2; 3 |])
              !candidates
          in
          match valid with
          | [ only ] ->
              g.(i).(j) <- only;
              changed := true
          | _ -> ()
        end
      done
    done
  done

(* total print time of every tile with a known shape:
 * base time x position factor (1 + tiles down + 1000 x tiles right) *)
let total_time (g : char array array) : int =
  let total = ref 0 in
  Array.iteri
    (fun i row ->
      Array.iteri
        (fun j tile ->
          let b = base_time tile in
          if b > 0 then total := !total + (b * (1 + i + (1000 * j))))
        row)
    g;
  !total

let part1 (input : string) : string =
  let g = Util.grid input in
  deduce g;
  string_of_int (total_time g)

(* part 2: repair every damaged trace so all traces form ONE closed loop.
 * SAT encoding: variable (tile, direction) = "this trace connects there";
 * exactly two true per tile, connections mutual, given tiles fixed. Solved
 * with a SAT solver (msat) plus lazy subtour cuts: whenever the model
 * contains several loops, add "some edge of this loop must cross outward".
 * a fresh solver is built per iteration (msat's incremental interface
 * dislikes clauses that falsify the previous model). *)
module Sat = Msat_sat
module A = Msat_sat.Int_lit

let shape_of_dirs (ds : int list) : char =
  let ds = List.sort compare ds in
  List.find
    (fun ch -> List.sort compare (Array.to_list (dirs_of ch)) = ds)
    shapes

let part2 (input : string) : string =
  let g = Util.grid input in
  let r = Array.length g and c = Array.length g.(0) in
  let tiles =
    List.filter_map
      (fun (i, j) -> if g.(i).(j) = '#' then None else Some (i, j))
      (List.concat (List.init r (fun i -> List.init c (fun j -> (i, j)))))
    |> Array.of_list
  in
  let n = Array.length tiles in
  let index = Hashtbl.create (2 * n) in
  Array.iteri (fun k t -> Hashtbl.replace index t k) tiles;
  let neighbor i j d = (i + fst delta.(d), j + snd delta.(d)) in
  let neighbor_ok i j d =
    let nr, nc = neighbor i j d in
    nr >= 0 && nr < r && nc >= 0 && nc < c && g.(nr).(nc) <> '#'
  in
  let cuts : int list list ref = ref [] in
  let rec loop () =
    let solver = Sat.create ~store_proof:false () in
    let atoms =
      Array.init n (fun k ->
          Array.init 4 (fun d ->
              Sat.make_atom solver (A.make ((4 * k) + d + 1))))
    in
    let var k d = atoms.(k).(d) in
    let add cl = Sat.add_clause_a solver cl () in
    (* materialize accumulated cut clauses with THIS solver's atoms *)
    List.iter
      (fun lits ->
        add
          (Array.of_list
             (List.map
                (fun l ->
                  if l > 0 then atoms.((l - 1) / 4).((l - 1) mod 4)
                  else Sat.Atom.neg atoms.((-l - 1) / 4).((-l - 1) mod 4))
                lits)))
      !cuts;
    Array.iter
      (fun t ->
        let k = Hashtbl.find index t in
        let i, j = t in
        match g.(i).(j) with
        | '.' ->
            let vs =
              Array.of_list (List.filter (neighbor_ok i j) [ 0; 1; 2; 3 ])
            in
            (* invalid directions are forbidden outright *)
            let invalid d = Sat.Atom.neg (var k d) in
            Array.iter
              (fun d -> if not (neighbor_ok i j d) then add [| invalid d |])
              [| 0; 1; 2; 3 |];
            let lits = Array.map (var k) vs in
            add lits;
            (* at least two: a true direction needs a second true one *)
            Array.iteri
              (fun a l ->
                let rest =
                  Array.of_list
                    (List.filteri (fun b _ -> b <> a) (Array.to_list lits))
                in
                add (Array.append [| Sat.Atom.neg l |] rest))
              lits;
            (* at most two *)
            for a = 0 to Array.length lits - 1 do
              for b = a + 1 to Array.length lits - 1 do
                for cc = b + 1 to Array.length lits - 1 do
                  add
                    [|
                      Sat.Atom.neg lits.(a);
                      Sat.Atom.neg lits.(b);
                      Sat.Atom.neg lits.(cc);
                    |]
                done
              done
            done
        | shape ->
            let ds = dirs_of shape in
            if Array.exists (fun d -> not (neighbor_ok i j d)) ds then
              failwith "given trace points at an obstruction";
            for d = 0 to 3 do
              if Array.mem d ds then add [| var k d |]
              else add [| Sat.Atom.neg (var k d) |]
            done)
      tiles;
    Array.iter
      (fun t ->
        let k = Hashtbl.find index t in
        let i, j = t in
        Array.iter
          (fun d ->
            if neighbor_ok i j d then begin
              let ni, nj = neighbor i j d in
              add
                [|
                  Sat.Atom.neg (var k d);
                  var (Hashtbl.find index (ni, nj)) (opp d);
                |]
            end)
          [| 0; 1; 2; 3 |])
      tiles;
    match Sat.solve solver with
    | Sat.Unsat _ -> failwith "no single-loop repair exists"
    | Sat.Sat _ -> (
        let dirs =
          Array.init n (fun k ->
              List.filter
                (fun d ->
                  Sat.eval_atom solver (var k d) = Msat.Solver_intf.L_true)
                [ 0; 1; 2; 3 ])
        in
        let connected k k2 =
          List.exists
            (fun d ->
              neighbor (fst tiles.(k)) (snd tiles.(k)) d = tiles.(k2)
              && List.mem d dirs.(k)
              && List.mem (opp d) dirs.(k2))
            [ 0; 1; 2; 3 ]
        in
        let seen = Array.make n false in
        let cycles = ref [] in
        for s0 = 0 to n - 1 do
          if not seen.(s0) then begin
            let cyc = ref [] in
            let rec go k =
              seen.(k) <- true;
              cyc := k :: !cyc;
              match
                List.find_opt
                  (fun k2 -> (not seen.(k2)) && connected k k2)
                  (List.filter_map
                     (fun d ->
                       Hashtbl.find_opt index
                         (neighbor (fst tiles.(k)) (snd tiles.(k)) d))
                     dirs.(k))
              with
              | Some k2 -> go k2
              | None -> ()
            in
            go s0;
            cycles := !cyc :: !cycles
          end
        done;
        match !cycles with
        | [ _ ] ->
            Array.iter
              (fun t ->
                let k = Hashtbl.find index t in
                let i, j = t in
                if g.(i).(j) = '.' then
                  match dirs.(k) with
                  | [ d1; d2 ] -> g.(i).(j) <- shape_of_dirs [ d1; d2 ]
                  | _ -> failwith "model degree is not two")
              tiles;
            string_of_int (total_time g)
        | cycles ->
            List.iter
              (fun cyc ->
                let in_cyc = Array.make n false in
                List.iter (fun k -> in_cyc.(k) <- true) cyc;
                let lits =
                  List.concat_map
                    (fun k ->
                      let i, j = tiles.(k) in
                      List.filter_map
                        (fun d ->
                          if not (neighbor_ok i j d) then None
                          else
                            match Hashtbl.find_opt index (neighbor i j d) with
                            | Some k2 when in_cyc.(k2) -> None
                            | _ -> Some ((4 * k) + d + 1))
                        [ 0; 1; 2; 3 ])
                    cyc
                in
                match lits with
                | [] -> failwith "a loop cannot cross outward"
                | _ -> cuts := lits :: !cuts)
              cycles;
            loop ())
  in
  loop ()
