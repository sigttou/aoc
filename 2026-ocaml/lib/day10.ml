(* --- Day 10: Icy Expanse ---
 * https://adventofcode.com/2026/day/10
 *)

(* regions are separated by blank lines; per region, BFS from every robot,
 * then min-cost assignment of robots to distinct shelters (bitmask DP);
 * multiply the per-region minima. *)

(* groups of consecutive non-empty lines *)
let blocks (input : string) : string list list =
  List.filter
    (fun l -> l <> [])
    (List.rev_map List.rev
       (List.rev
          (List.fold_left
             (fun acc line ->
               match acc with
               | [] -> if line = "" then acc else [ [ line ] ]
               | cur :: rest ->
                   if line = "" then [] :: acc else (line :: cur) :: rest)
             []
             (String.split_on_char '\n' input))))

let popcount n =
  let rec go n acc = if n = 0 then acc else go (n lsr 1) (acc + (n land 1)) in
  go n 0

(* BFS distances from (sr, sc) over every non-obstruction tile *)
let bfs (g : char array array) (sr, sc) : int array array =
  let r = Array.length g and c = Array.length g.(0) in
  let d = Array.make_matrix r c max_int in
  d.(sr).(sc) <- 0;
  let rec go = function
    | [] -> ()
    | (i, j) :: rest ->
        let step = d.(i).(j) + 1 in
        let next =
          List.filter
            (fun (ni, nj) ->
              ni >= 0 && ni < r && nj >= 0 && nj < c
              && g.(ni).(nj) <> '#'
              && d.(ni).(nj) = max_int)
            [ (i - 1, j); (i + 1, j); (i, j - 1); (i, j + 1) ]
        in
        List.iter (fun (ni, nj) -> d.(ni).(nj) <- step) next;
        go (rest @ next)
  in
  go [ (sr, sc) ];
  d

let region_min (g : char array array) : int =
  let robots = ref [] and shelters = ref [] in
  Array.iteri
    (fun i row ->
      Array.iteri
        (fun j t ->
          match t with
          | '@' -> robots := (i, j) :: !robots
          | 'S' -> shelters := (i, j) :: !shelters
          | _ -> ())
        row)
    g;
  let robots = Array.of_list !robots and shelters = Array.of_list !shelters in
  let k = Array.length robots in
  let dist = Array.init k (fun i -> bfs g robots.(i)) in
  let cost i j =
    let sr, sc = shelters.(j) in
    dist.(i).(sr).(sc)
  in
  (* bitmask DP: dp[mask] = min cost of seating the robots of popcount(mask)
   * on the shelters marked in mask *)
  let size = 1 lsl k in
  let dp = Array.make size max_int in
  dp.(0) <- 0;
  for mask = 0 to size - 1 do
    if dp.(mask) < max_int then begin
      let i = popcount mask in
      if i < k then
        for j = 0 to k - 1 do
          if mask land (1 lsl j) = 0 then begin
            let c = cost i j in
            (* skip unreachable robot/shelter pairs *)
            if c < max_int then begin
              let v = dp.(mask) + c in
              let nm = mask lor (1 lsl j) in
              if v < dp.(nm) then dp.(nm) <- v
            end
          end
        done
    end
  done;
  dp.(size - 1)

let part1 (input : string) : string =
  let product =
    List.fold_left
      (fun acc b -> acc * region_min (Util.grid (String.concat "\n" b)))
      1 (blocks input)
  in
  string_of_int product

(* part 2: broadcast mode — every robot obeys the same instruction; a robot
 * moves iff its target is walkable. the regions' free space splits into
 * per-robot compartments (disconnected, one robot + one shelter each), so
 * robots never interact and each robot is an independent deterministic
 * automaton. A* over joint states, h = the furthest robot's maze distance
 * to its shelter, ties broken by preferring deeper states. *)

module StateMap = Map.Make (struct
  type t = int array

  let compare a b = Array.compare compare a b
end)

module StateHash = Hashtbl.Make (struct
  type t = int array

  let equal a b = a = b
  let hash a = Array.fold_left (fun acc x -> (acc * 1000003) + x) 7 a
end)

(* minimal binary heap of (f, negg, state): pops smallest f, then largest g *)
module StateHeap = struct
  type t = { mutable data : (int * int * int array) array; mutable len : int }

  let create () = { data = Array.make 1024 (0, 0, [||]); len = 0 }

  let compare_key (f1, n1, _) (f2, n2, _) =
    if f1 <> f2 then compare f1 f2 else compare n1 n2

  let rec up h i =
    if i > 0 then begin
      let p = (i - 1) / 2 in
      if compare_key h.data.(i) h.data.(p) < 0 then begin
        let tmp = h.data.(i) in
        h.data.(i) <- h.data.(p);
        h.data.(p) <- tmp;
        up h p
      end
    end

  let rec down h i =
    let n = h.len in
    let best = ref i in
    let l = (2 * i) + 1 and r = (2 * i) + 2 in
    if l < n && compare_key h.data.(l) h.data.(!best) < 0 then best := l;
    if r < n && compare_key h.data.(r) h.data.(!best) < 0 then best := r;
    if !best <> i then begin
      let tmp = h.data.(i) in
      h.data.(i) <- h.data.(!best);
      h.data.(!best) <- tmp;
      down h !best
    end

  let push h f negg st =
    if h.len = Array.length h.data then begin
      let bigger = Array.make (2 * h.len) (0, 0, [||]) in
      Array.blit h.data 0 bigger 0 h.len;
      h.data <- bigger
    end;
    h.data.(h.len) <- (f, negg, st);
    h.len <- h.len + 1;
    up h (h.len - 1)

  let pop h =
    let top = h.data.(0) in
    h.len <- h.len - 1;
    h.data.(0) <- h.data.(h.len);
    down h 0;
    top

  let is_empty h = h.len = 0
end

type compartment = {
  next_tbl : int array array;
      (* next_tbl.(m).(d): tile index after broadcast d *)
  dist_home : int array; (* maze distance to the shelter, per tile *)
  start : int; (* tile index of the robot *)
}

let delta = [| (-1, 0); (1, 0); (0, -1); (0, 1) |]

let part2 (input : string) : string =
  let product = ref 1 in
  List.iter
    (fun g ->
      let r = Array.length g and c = Array.length g.(0) in
      (* flood-fill compartments; each holds exactly one robot + one shelter *)
      let seen = Array.make_matrix r c false in
      let comps = ref [] in
      for i = 0 to r - 1 do
        for j = 0 to c - 1 do
          if g.(i).(j) <> '#' && not seen.(i).(j) then begin
            seen.(i).(j) <- true;
            let comp = ref [ (i, j) ] in
            let rec go (i, j) =
              Array.iter
                (fun d ->
                  let ni, nj = (i + fst d, j + snd d) in
                  if
                    ni >= 0 && ni < r && nj >= 0 && nj < c
                    && g.(ni).(nj) <> '#'
                    && not seen.(ni).(nj)
                  then begin
                    seen.(ni).(nj) <- true;
                    comp := (ni, nj) :: !comp;
                    go (ni, nj)
                  end)
                delta
            in
            go (i, j);
            comps := List.rev !comp :: !comps
          end
        done
      done;
      let comps =
        List.map
          (fun comp ->
            let n = List.length comp in
            let coords = Array.of_list comp in
            let cidx = Hashtbl.create n in
            Array.iteri (fun m t -> Hashtbl.replace cidx t m) coords;
            let robot = List.find (fun t -> g.(fst t).(snd t) = '@') comp in
            let shelter = List.find (fun t -> g.(fst t).(snd t) = 'S') comp in
            let next_tbl =
              Array.init n (fun m ->
                  let i, j = coords.(m) in
                  Array.init 4 (fun d ->
                      let ni, nj = (i + fst delta.(d), j + snd delta.(d)) in
                      match Hashtbl.find_opt cidx (ni, nj) with
                      | Some x -> x
                      | None -> m))
            in
            (* maze distance to the shelter, per tile *)
            let dist_home = Array.make n max_int in
            dist_home.(Hashtbl.find cidx shelter) <- 0;
            let rec bfs_home = function
              | [] -> ()
              | (i, j) :: rest ->
                  let step = dist_home.(Hashtbl.find cidx (i, j)) + 1 in
                  let next =
                    List.filter
                      (fun (ni, nj) ->
                        match Hashtbl.find_opt cidx (ni, nj) with
                        | Some x -> dist_home.(x) = max_int
                        | None -> false)
                      [ (i - 1, j); (i + 1, j); (i, j - 1); (i, j + 1) ]
                  in
                  List.iter
                    (fun (ni, nj) ->
                      dist_home.(Hashtbl.find cidx (ni, nj)) <- step)
                    next;
                  bfs_home (rest @ next)
            in
            bfs_home [ shelter ];
            { next_tbl; dist_home; start = Hashtbl.find cidx robot })
          !comps
      in
      let comps = Array.of_list comps in
      let k = Array.length comps in
      (* A* over the joint state (one position per compartment) *)
      let h_of (state : int array) =
        let h = ref 0 in
        for i = 0 to k - 1 do
          let d = comps.(i).dist_home.(state.(i)) in
          if d > !h then h := d
        done;
        !h
      in
      let start = Array.init k (fun i -> comps.(i).start) in
      let l =
        let h0 = h_of start in
        if h0 = 0 then 0
        else begin
          let best = StateHash.create 1024 in
          StateHash.replace best start 0;
          let heap = StateHeap.create () in
          StateHeap.push heap h0 0 start;
          let rec astar () =
            if StateHeap.is_empty heap then failwith "no broadcast solution";
            let _, negg, st = StateHeap.pop heap in
            let g = -negg in
            match StateHash.find_opt best st with
            | Some bg when bg < g -> astar ()
            | _ ->
                if h_of st = 0 then g
                else begin
                  Array.iter
                    (fun d ->
                      let ns =
                        Array.init k (fun i -> comps.(i).next_tbl.(st.(i)).(d))
                      in
                      let ng = g + 1 in
                      let skip =
                        match StateHash.find_opt best ns with
                        | Some bg2 -> bg2 <= ng
                        | None -> false
                      in
                      if not skip then begin
                        StateHash.replace best ns ng;
                        StateHeap.push heap (ng + h_of ns) (-ng) ns
                      end)
                    [| 0; 1; 2; 3 |];
                  astar ()
                end
          in
          astar ()
        end
      in
      product := !product * l)
    (List.map (fun b -> Util.grid (String.concat "\n" b)) (blocks input));
  string_of_int !product
