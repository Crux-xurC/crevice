(* crevice: reads the compiler's typed trees (.cmt) and says, for every
   top-level function of a file, where it is (extent) and what the names in
   its body resolve to (names). Nothing is guessed from the text. *)

open Typedtree

type position = { line : int; col : int; offset : int }

type name_kind =
  | Value  (** a value of another module, by its resolved path: Stdlib.max *)
  | Own  (** a top-level value of the same file *)
  | Constructor of string  (** a constructor, with its type's path *)

type name = { name : string; kind : name_kind }

type func = {
  source : string;  (** the source file, relative to the build's root *)
  modname : string;  (** the compiled module's name: Sample__Calc *)
  fname : string;
  start_ : position;
  end_ : position;
  type_ : string;  (** the inferred type, printed by the compiler *)
  names : name list;  (** unique, in order of first appearance *)
}

let position (p : Lexing.position) =
  { line = p.pos_lnum; col = p.pos_cnum - p.pos_bol; offset = p.pos_cnum }

let type_path ty =
  match Types.get_desc ty with
  | Types.Tconstr (p, _, _) -> Path.name p
  | _ -> "?"

(* The names a body uses, in expressions and in patterns (a constructor
   matched on is a name too). A local variable (an argument, a let inside)
   is left out: only what crosses the function's boundary is a name here. *)
let names_of ~own body =
  let seen = Hashtbl.create 16 and acc = ref [] in
  let add n =
    if not (Hashtbl.mem seen n) then (
      Hashtbl.add seen n ();
      acc := n :: !acc)
  in
  let expr self e =
    (match e.exp_desc with
    | Texp_ident (Path.Pident id, _, _) ->
        if List.exists (Ident.same id) own then
          add { name = Ident.name id; kind = Own }
    | Texp_ident (p, _, _) -> add { name = Path.name p; kind = Value }
    | Texp_construct (lid, cd, _) ->
        add
          {
            name = Longident.last lid.txt;
            kind = Constructor (type_path cd.Data_types.cstr_res);
          }
    | _ -> ());
    Tast_iterator.default_iterator.expr self e
  in
  let pat : type k. Tast_iterator.iterator -> k general_pattern -> unit =
   fun self p ->
    (match p.pat_desc with
    | Tpat_construct (lid, cd, _, _) ->
        add
          {
            name = Longident.last lid.txt;
            kind = Constructor (type_path cd.Data_types.cstr_res);
          }
    | _ -> ());
    Tast_iterator.default_iterator.pat self p
  in
  let it = { Tast_iterator.default_iterator with expr; pat } in
  it.expr it body;
  List.rev !acc

let bound_ident vb =
  match vb.vb_pat.pat_desc with Tpat_var (id, _, _) -> Some id | _ -> None

(* The functions of one .cmt. Only top-level `let` bindings of a plain name
   (as Xipe Totec reads them); nested modules are not read. *)
let of_cmt path =
  let cmt = Cmt_format.read_cmt path in
  match (cmt.cmt_annots, cmt.cmt_sourcefile) with
  | Cmt_format.Implementation str, Some source ->
      let bindings =
        List.concat_map
          (fun item ->
            match item.str_desc with Tstr_value (_, vbs) -> vbs | _ -> [])
          str.str_items
      in
      let own = List.filter_map bound_ident bindings in
      List.filter_map
        (fun vb ->
          match bound_ident vb with
          | None -> None
          | Some id ->
              Some
                {
                  source;
                  modname = cmt.cmt_modname;
                  fname = Ident.name id;
                  start_ = position vb.vb_loc.loc_start;
                  end_ = position vb.vb_loc.loc_end;
                  type_ =
                    Format.asprintf "%a" Printtyp.type_expr vb.vb_expr.exp_type;
                  names = names_of ~own vb.vb_expr;
                })
        bindings
  | _ -> []

(* Every .cmt under a directory (dune puts them in .<lib>.objs/byte/). *)
let rec find_cmts dir =
  Sys.readdir dir |> Array.to_list |> List.sort compare
  |> List.concat_map (fun entry ->
         let p = Filename.concat dir entry in
         if Sys.is_directory p then find_cmts p
         else if Filename.check_suffix p ".cmt" then [ p ]
         else [])

(* The functions of a dune project already built (its _build/default). *)
let of_project root =
  let build = Filename.concat root (Filename.concat "_build" "default") in
  if not (Sys.file_exists build && Sys.is_directory build) then
    Error
      (Printf.sprintf "no %s: build the project first (dune build)" build)
  else
    let funcs = List.concat_map of_cmt (find_cmts build) in
    let funcs =
      List.sort
        (fun a b -> compare (a.source, a.start_.offset) (b.source, b.start_.offset))
        funcs
    in
    Ok funcs

let json_of_position p : Yojson.Safe.t =
  `Assoc [ ("line", `Int p.line); ("col", `Int p.col); ("offset", `Int p.offset) ]

let json_of_name n : Yojson.Safe.t =
  match n.kind with
  | Value -> `Assoc [ ("name", `String n.name); ("kind", `String "value") ]
  | Own -> `Assoc [ ("name", `String n.name); ("kind", `String "own") ]
  | Constructor ty ->
      `Assoc
        [ ("name", `String n.name); ("kind", `String "constructor"); ("type", `String ty) ]

let to_json f : Yojson.Safe.t =
  `Assoc
    [
      ("source", `String f.source);
      ("module", `String f.modname);
      ("name", `String f.fname);
      ( "extent",
        `Assoc [ ("start", json_of_position f.start_); ("end", json_of_position f.end_) ] );
      ("type", `String f.type_);
      ("names", `List (List.map json_of_name f.names));
    ]
