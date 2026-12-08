(* crevice <project root>
   Prints one JSON object a line for each top-level function of an OCaml
   dune project that has been built (its .cmt files under _build/default). *)

let () =
  match Sys.argv with
  | [| _; root |] -> (
      match Crevice.of_project root with
      | Ok funcs ->
          List.iter
            (fun f -> print_endline (Yojson.Safe.to_string (Crevice.to_json f)))
            funcs
      | Error msg ->
          prerr_endline ("crevice: " ^ msg);
          exit 1)
  | _ ->
      prerr_endline "usage: crevice <project root>";
      exit 2
