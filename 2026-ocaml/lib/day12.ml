(* Day 12: recursive room deployment. Track exact entry/exit tile positions per
   room per level; each level's side tables are rebuilt from the previous
   level's via a Dijkstra over the room's sub-room grid. *)

type exit_ = int * int * int * int (* steps, next side, next x, next y *)

type room = {
  mapg : char array array; (* recursive diagram: sub-room names *)
  tmpl : char array array; (* mundane map *)
  tbls : (int * int, exit_ list) Hashtbl.t array; (* 0=L 1=R 2=T 3=B *)
}

(* movement offsets: Right, Down, Left, Up *)
let dirs = [| (1, 0); (0, 1); (-1, 0); (0, -1) |]

(* Dijkstra state: step count, sub-room (mx,my), global tile (x,y), entry
   side *)
type st = { s : int; mx : int; my : int; x : int; y : int; d : int }

(* min-heap of Dijkstra states, ordered by step count *)
module Q = struct
  type t = { mutable a : st array; mutable n : int }

  let create () =
    { a = Array.make 64 { s = 0; mx = 0; my = 0; x = 0; y = 0; d = 0 }; n = 0 }

  let swap a i j =
    let e = a.(i) in
    a.(i) <- a.(j);
    a.(j) <- e

  let rec up h i =
    if i > 0 then
      let p = (i - 1) / 2 in
      if h.a.(i).s < h.a.(p).s then (
        swap h.a i p;
        up h p)

  let rec down h i =
    let l = (2 * i) + 1 and r = (2 * i) + 2 in
    let m = if l < h.n && h.a.(l).s < h.a.(i).s then l else i in
    let m = if r < h.n && h.a.(r).s < h.a.(m).s then r else m in
    if m <> i then (
      swap h.a i m;
      down h m)

  let ensure h =
    if h.n = Array.length h.a then (
      let a = Array.make (h.n * 2) h.a.(0) in
      Array.blit h.a 0 a 0 h.n;
      h.a <- a)

  let add h e =
    ensure h;
    h.a.(h.n) <- e;
    h.n <- h.n + 1;
    up h (h.n - 1)

  let is_empty h = h.n = 0

  let pop h =
    let top = h.a.(0) in
    h.n <- h.n - 1;
    if h.n > 0 then (
      h.a.(0) <- h.a.(h.n);
      down h 0);
    top
end

(* map_pos delta per next side: Left means the next room is to the right *)
let mpd = [| (1, 0); (-1, 0); (0, 1); (0, -1) |]

let parse (input : string) : (char, room) Hashtbl.t =
  let rooms = Hashtbl.create 64 in
  let cur = ref None and acc = ref [] in
  let finish () =
    match !cur with
    | None -> ()
    | Some name ->
        let ls = Array.of_list (List.rev !acc) in
        let n = Array.length ls / 2 in
        let g a =
          Array.map (fun s -> Array.init (String.length s) (String.get s)) a
        in
        let r =
          {
            mapg = g (Array.sub ls 0 n);
            tmpl = g (Array.sub ls n (Array.length ls - n));
            tbls = Array.init 4 (fun _ -> Hashtbl.create 8);
          }
        in
        Hashtbl.replace rooms name r
  in
  String.split_on_char '\n' input
  |> List.iter (fun l ->
      if String.length l > 6 && String.sub l 0 5 = "Room " then begin
        finish ();
        cur := Some l.[6];
        acc := []
      end
      else if String.trim l <> "" then acc := l :: !acc);
  finish ();
  rooms

(* BFS across a mundane map; out-of-bounds tiles are walkable and (after two
   steps, so the entry step cannot instantly undo itself) recorded as exits. The
   first step back out is dropped: it is already marked seen, and every longer
   route to that tile would have to pass through the entry tile. *)
let exits_mundane (sx, sy) (g : char array array) : exit_ list =
  let h = Array.length g and w = Array.length g.(0) in
  let seen = Hashtbl.create 512 in
  let q = Queue.create () in
  Hashtbl.add seen (sx, sy) ();
  Queue.add ((sx, sy), 0) q;
  let res = ref [] in
  while not (Queue.is_empty q) do
    let (x, y), s = Queue.pop q in
    if x < 0 || y < 0 || x >= w || y >= h then
      begin if s > 1 then
        if y = -1 then res := (s, 3, x, y) :: !res
        else if y = h then res := (s, 2, x, y) :: !res
        else if x = -1 then res := (s, 1, x, y) :: !res
        else if x = w then res := (s, 0, x, y) :: !res
      end
    else
      Array.iter
        (fun (dx, dy) ->
          let nx, ny = (x + dx, y + dy) in
          let walkable =
            nx < 0 || ny < 0 || nx >= w || ny >= h || g.(ny).(nx) <> '#'
          in
          if walkable && not (Hashtbl.mem seen (nx, ny)) then begin
            Hashtbl.add seen (nx, ny) ();
            Queue.add ((nx, ny), s + 1) q
          end)
        dirs
  done;
  !res

let base_tables (r : room) : unit =
  let t = r.tmpl in
  let h = Array.length t and w = Array.length t.(0) in
  let add side pos l = if l <> [] then Hashtbl.replace r.tbls.(side) pos l in
  for x = 0 to w - 1 do
    if t.(0).(x) = '.' then add 2 (x, 0) (exits_mundane (x, 0) t);
    if t.(h - 1).(x) = '.' then add 3 (x, h - 1) (exits_mundane (x, h - 1) t)
  done;
  for y = 0 to h - 1 do
    if t.(y).(0) = '.' then add 0 (0, y) (exits_mundane (0, y) t);
    if t.(y).(w - 1) = '.' then add 1 (w - 1, y) (exits_mundane (w - 1, y) t)
  done

(* Dijkstra over the sub-room grid of [mp], entering at global tile [sx,sy]
   through side [dir]; exits are the tiles just outside the map's bounds. *)
let exits_rec (mx0, my0) (sx, sy) dir (mp : char array array)
    (rooms : (char, room) Hashtbl.t) width height : exit_ list =
  let h = Array.length mp and w = Array.length mp.(0) in
  let best = Hashtbl.create 1024 in
  Hashtbl.add best (sx, sy) 0;
  let res = ref [] in
  let heap = Q.create () in
  Q.add heap { s = 0; mx = mx0; my = my0; x = sx; y = sy; d = dir };
  while not (Q.is_empty heap) do
    let { s = steps; mx; my; x; y; d } = Q.pop heap in
    if mx < 0 || my < 0 || mx >= w || my >= h then
      begin if steps > 0 then
        if my = -1 then res := (steps, 3, x, y) :: !res
        else if my = h then res := (steps, 2, x, y) :: !res
        else if mx = -1 then res := (steps, 1, x, y) :: !res
        else if mx = w then res := (steps, 0, x, y) :: !res
      end
    else begin
      let r = Hashtbl.find rooms mp.(my).(mx) in
      match Hashtbl.find_opt r.tbls.(d) (x mod width, y mod height) with
      | None -> ()
      | Some exits ->
          List.iter
            (fun (nst, nd, nx0, ny0) ->
              let nx = (mx * width) + nx0 and ny = (my * height) + ny0 in
              let tot = steps + nst in
              match Hashtbl.find_opt best (nx, ny) with
              | Some old when old <= tot -> ()
              | _ ->
                  Hashtbl.replace best (nx, ny) tot;
                  let dx, dy = mpd.(nd) in
                  Q.add heap
                    {
                      s = tot;
                      mx = mx + dx;
                      my = my + dy;
                      x = nx;
                      y = ny;
                      d = nd;
                    })
            exits
    end
  done;
  !res

let expand (r : room) (rooms : (char, room) Hashtbl.t) width height : room =
  let mp = r.mapg in
  let h = Array.length mp and w = Array.length mp.(0) in
  let nt = Array.init 4 (fun _ -> Hashtbl.create 16) in
  let sub c = Hashtbl.find rooms c in
  for x = 0 to w - 1 do
    Hashtbl.iter
      (fun (sx, sy) _ ->
        match
          exits_rec (x, 0) ((x * width) + sx, sy) 2 mp rooms width height
        with
        | [] -> ()
        | l -> Hashtbl.replace nt.(2) ((x * width) + sx, sy) l)
      (sub mp.(0).(x)).tbls.(2);
    Hashtbl.iter
      (fun (sx, sy) _ ->
        let pos = ((x * width) + sx, ((h - 1) * height) + sy) in
        match exits_rec (x, h - 1) pos 3 mp rooms width height with
        | [] -> ()
        | l -> Hashtbl.replace nt.(3) pos l)
      (sub mp.(h - 1).(x)).tbls.(3)
  done;
  for y = 0 to h - 1 do
    Hashtbl.iter
      (fun (sx, sy) _ ->
        match
          exits_rec (0, y) (sx, (y * height) + sy) 0 mp rooms width height
        with
        | [] -> ()
        | l -> Hashtbl.replace nt.(0) (sx, (y * height) + sy) l)
      (sub mp.(y).(0)).tbls.(0);
    Hashtbl.iter
      (fun (sx, sy) _ ->
        let pos = (((w - 1) * width) + sx, (y * height) + sy) in
        match exits_rec (w - 1, y) pos 1 mp rooms width height with
        | [] -> ()
        | l -> Hashtbl.replace nt.(1) pos l)
      (sub mp.(y).(w - 1)).tbls.(1)
  done;
  { mapg = mp; tmpl = r.tmpl; tbls = nt }

let solve (input : string) : int =
  let rooms = parse input in
  Hashtbl.iter (fun _ r -> base_tables r) rooms;
  let base = (Hashtbl.find rooms 'T').mapg in
  let w0 = Array.length base.(0) and h0 = Array.length base in
  let width = ref w0 and height = ref h0 in
  for _ = 1 to 8 do
    let next = Hashtbl.create 64 in
    Hashtbl.iter
      (fun name r -> Hashtbl.replace next name (expand r rooms !width !height))
      rooms;
    Hashtbl.iter (fun name r -> Hashtbl.replace rooms name r) next;
    width := !width * w0;
    height := !height * h0
  done;
  let best = ref max_int in
  Array.iteri
    (fun y _ ->
      let r = Hashtbl.find rooms base.(y).(0) in
      Hashtbl.iter
        (fun (_, sy) _ ->
          List.iter
            (fun (steps, nd, _, _) ->
              if nd = 0 && steps - 1 < !best then best := steps - 1)
            (exits_rec (0, y)
               (0, (y * !height) + sy)
               0 base rooms !width !height))
        r.tbls.(0))
    base;
  !best

let part1 (input : string) : string = string_of_int (solve input)

(* the puzzle has a single part *)
let part2 = part1
