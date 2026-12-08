let clamp lo hi x = if x < lo then lo else if x > hi then hi else x

let safe_div a b = if b = 0 then None else Some (a / b)

let twice_clamped x =
  let y = x * 2 in
  clamp 0 10 y

let rec count = function [] -> 0 | _ :: rest -> 1 + count rest

let (a_pair_is_not_a_function, _) = (1, 2)
