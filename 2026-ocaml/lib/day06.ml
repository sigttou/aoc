(* --- Day 6: Obscured Airfield ---
 * https://adventofcode.com/2026/day/6
 *)

(* the wires are a square k*k grid graph; rebuild the embedding:
 * - the 4 degree-2 nodes are the corners
 * - A and B at graph distance 2*(k-1) are opposite corners
 * - with A=(0,0), B=(k-1,k-1) and C, D the remaining corners,
 *   x = (dist A + dist D - (k-1)) / 2, y = (dist A + dist C - (k-1)) / 2
 * (C and D may be swapped: that mirrors the grid, which only part 2
 * resolves via the anchor lights 1, 2, 3) *)
let parse (input : string) : (int * int list) list =
  let adj = Hashtbl.create 1024 in
  let add_edge u v =
    let link a b =
      let l = Option.value ~default:[] (Hashtbl.find_opt adj a) in
      if not (List.mem b l) then Hashtbl.replace adj a (b :: l)
    in
    link u v;
    link v u
  in
  Util.lines input
  |> List.iter (fun line ->
      match String.index_opt line '-' with
      | None -> ()
      | Some i ->
          let u = int_of_string (String.sub line 0 i) in
          String.sub line (i + 1) (String.length line - i - 1)
          |> String.split_on_char ','
          |> List.iter (fun x -> add_edge u (int_of_string x)));
  Hashtbl.fold (fun u l acc -> (u, l) :: acc) adj []

(* BFS distances from [src] over ids in [adj] *)
let distances (adj : (int * int list) list) (src : int) : int -> int =
  let d = Hashtbl.create 1024 in
  Hashtbl.replace d src 0;
  let rec go = function
    | [] -> ()
    | u :: rest ->
        let du = Option.value ~default:0 (Hashtbl.find_opt d u) in
        let fresh =
          List.filter (fun v -> not (Hashtbl.mem d v)) (List.assoc u adj)
        in
        List.iter (fun v -> Hashtbl.replace d v (du + 1)) fresh;
        go (rest @ fresh)
  in
  go [ src ];
  fun v -> Option.value ~default:max_int (Hashtbl.find_opt d v)

(* grid coordinates for every light, up to mirroring/rotation *)
let embed (adj : (int * int list) list) : int -> int * int =
  let n = List.length adj in
  let k = int_of_float (Float.round (sqrt (float_of_int n))) in
  assert (k * k = n);
  let corners =
    List.filter_map
      (fun (u, l) -> if List.length l = 2 then Some u else None)
      adj
  in
  assert (List.length corners = 4);
  let dist = distances adj in
  let a = List.nth corners 0 in
  let db = dist a in
  let b = List.find (fun c -> db c = 2 * (k - 1)) corners in
  let c, d =
    List.filter (fun x -> x <> a && x <> b) corners |> fun l ->
    (List.nth l 0, List.nth l 1)
  in
  let da, dc, dd = (dist a, dist c, dist d) in
  fun u -> ((da u + dd u - (k - 1)) / 2, (da u + dc u - (k - 1)) / 2)

let part1 (input : string) : string =
  let adj = parse input in
  let n = List.length adj in
  let k = int_of_float (Float.round (sqrt (float_of_int n))) in
  let pos = embed adj in
  match
    List.find_map
      (fun (u, _) ->
        let x, y = pos u in
        if x = (k - 1) / 2 && y = (k - 1) / 2 then Some u else None)
      adj
  with
  | Some u -> string_of_int u
  | None -> failwith "no center"

(* part 2: pin the orientation with lights 1, 2, 3 at fixed coordinates:
 * try all 8 rotations/reflections of the square lattice, keep the one
 * mapping all three anchors onto their targets, apply it to light 2026 *)
let part2 (input : string) : string =
  let adj = parse input in
  let pos = embed adj in
  let anchors = [ (1, (47, 30)); (2, (29, 59)); (3, (56, 35)) ] in
  let mats =
    [
      (1, 0, 0, 1);
      (1, 0, 0, -1);
      (-1, 0, 0, 1);
      (-1, 0, 0, -1);
      (0, 1, 1, 0);
      (0, 1, -1, 0);
      (0, -1, 1, 0);
      (0, -1, -1, 0);
    ]
  in
  let fits a b c d =
    let q1, q2, q3 =
      ( snd (List.nth anchors 0),
        snd (List.nth anchors 1),
        snd (List.nth anchors 2) )
    in
    let p1, p2, p3 = (pos 1, pos 2, pos 3) in
    let tx = fst q1 - ((a * fst p1) + (b * snd p1)) in
    let ty = snd q1 - ((c * fst p1) + (d * snd p1)) in
    let map (x, y) = ((a * x) + (b * y) + tx, (c * x) + (d * y) + ty) in
    if map p2 = q2 && map p3 = q3 then Some map else None
  in
  match List.find_map (fun (a, b, c, d) -> fits a b c d) mats with
  | Some map ->
      let x, y = map (pos 2026) in
      Printf.sprintf "%d,%d" x y
  | None -> failwith "no orientation fits"
