let cmt = "fixture/.fixture.objs/byte/fixture__Calc.cmt"
let funcs = Crevice.of_cmt cmt
let find n = List.find (fun f -> f.Crevice.fname = n) funcs

let names f =
  List.map
    (fun n ->
      match n.Crevice.kind with
      | Crevice.Value -> "value " ^ n.name
      | Own -> "own " ^ n.name
      | Constructor ty -> "constructor " ^ n.name ^ " : " ^ ty)
    f.Crevice.names

let check what expected got =
  if expected <> got then (
    Printf.eprintf "FAIL %s\n  expected: %s\n  got:      %s\n" what
      (String.concat "; " expected) (String.concat "; " got);
    exit 1)

let () =
  (* only plain names bound at the top level are functions *)
  check "functions" [ "clamp"; "safe_div"; "twice_clamped"; "count" ]
    (List.map (fun f -> f.Crevice.fname) funcs);
  let clamp = find "clamp" in
  check "source" [ "test/fixture/calc.ml"; "Fixture__Calc" ]
    [ clamp.source; clamp.modname ];
  check "clamp's names" [ "value Stdlib.<"; "value Stdlib.>" ] (names clamp);
  check "clamp's type" [ "'a -> 'a -> 'a -> 'a" ] [ clamp.type_ ];
  check "clamp's extent"
    [ "1:0 @0"; "1:67 @67" ]
    [ Printf.sprintf "%d:%d @%d" clamp.start_.line clamp.start_.col clamp.start_.offset;
      Printf.sprintf "%d:%d @%d" clamp.end_.line clamp.end_.col clamp.end_.offset ];
  check "safe_div's names"
    [ "value Stdlib.="; "constructor None : option"; "constructor Some : option"; "value Stdlib./" ]
    (names (find "safe_div"));
  (* a local let and the arguments are left out; a call to the same file is own *)
  check "twice_clamped's names" [ "value Stdlib.*"; "own clamp" ] (names (find "twice_clamped"));
  (* a recursive call is own too; constructors matched on are names *)
  check "count's names"
    [ "constructor [] : list"; "constructor :: : list"; "value Stdlib.+"; "own count" ]
    (names (find "count"));
  (* the extents follow each other and do not overlap *)
  let rec ordered = function
    | a :: (b :: _ as rest) -> a.Crevice.end_.offset <= b.Crevice.start_.offset && ordered rest
    | _ -> true
  in
  if not (ordered funcs) then (prerr_endline "FAIL extents overlap"; exit 1);
  print_endline "crevice: all checks passed"
