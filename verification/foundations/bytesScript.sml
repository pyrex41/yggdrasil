open HolKernel Parse boolLib bossLib listTheory;
val _ = new_theory "bytes";

Datatype:
  token = Mark num | Word (num list) | Quoted (num list)
End

Definition plain_def:
  plain c <=> 33 <= c /\ c <= 126 /\ ~MEM c [34;40;41;92]
End

Definition literal_def:
  literal c <=> MEM c [10;16;17] \/
    (32 <= c /\ c <= 126 /\ c <> 34 /\ c <> 92)
End

Definition split_def:
  (split P [] = ([],[])) /\
  (split P (c::cs) =
    if P c then (c::FST (split P cs),SND (split P cs)) else ([],c::cs))
End

Theorem split_prefix:
  !xs ys. EVERY P xs /\ (ys = [] \/ ~P (HD ys)) ==>
    split P (xs ++ ys) = (xs,ys)
Proof
  Induct >> simp[split_def] >- (Cases >> simp[split_def]) >>
  gen_tac >> strip_tac >> first_x_assum (qspec_then `ys` mp_tac) >> simp[split_def] >> metis_tac[pairTheory.FST,pairTheory.SND]
QED

Theorem split_parts:
  !xs. FST (split P xs) ++ SND (split P xs) = xs /\
       EVERY P (FST (split P xs)) /\
       (SND (split P xs) = [] \/ ~P (HD (SND (split P xs))))
Proof
  Induct >> simp[split_def] >> rw[] >> fs[]
QED

Definition spell_def:
  (spell (Mark c) = [c]) /\
  (spell (Word cs) = cs) /\
  (spell (Quoted cs) = 34::(cs ++ [34]))
End

Definition allowed_def:
  (allowed (Mark c) rest <=> MEM c [10;32;40;41]) /\
  (allowed (Word cs) rest <=> cs <> [] /\ LENGTH cs <= 256 /\ EVERY plain cs /\
     (rest = [] \/ ~plain (HD rest))) /\
  (allowed (Quoted cs) rest <=> EVERY literal cs)
End

Definition scan_def:
  (scan [] = NONE) /\
  (scan (c::cs) =
    if MEM c [10;32;40;41] then SOME (Mark c,cs)
    else if c = 34 then
      case split literal cs of
        (s,34::rest) => SOME (Quoted s,rest)
      | _ => NONE
    else if plain c then
      let (s,rest) = split plain cs in
        if LENGTH s < 256 then SOME (Word (c::s),rest) else NONE
    else NONE)
End

Theorem scan_complete:
  !t rest. allowed t rest ==> scan (spell t ++ rest) = SOME (t,rest)
Proof
  Cases >> simp[allowed_def,spell_def,scan_def] >-
    (Cases_on `l` >> simp[scan_def] >> gen_tac >> disch_then (fn th => MAP_EVERY ASSUME_TAC (CONJUNCTS th)) >>
     `split plain (t ++ rest) = (t,rest)` by (irule split_prefix >> simp[]) >>
     `~MEM h [10;32;40;41] /\ h <> 34` by (fs[plain_def] >> decide_tac) >>
     fs[] >> simp[] >> decide_tac) >>
  gen_tac >> strip_tac >> `split literal (l ++ 34::rest) = (l,34::rest)` by
    (irule split_prefix >> simp[literal_def]) >> ONCE_REWRITE_TAC[GSYM APPEND_ASSOC] >> ASM_REWRITE_TAC[APPEND] >> simp[]
QED

Definition render_def:
  (render [] = []) /\
  (render (t::ts) = spell t ++ render ts)
End

Definition canonical_def:
  (canonical [] <=> T) /\
  (canonical (t::ts) <=> allowed t (render ts) /\ canonical ts)
End

Definition lex_def:
  (lex 0 bs = if bs = [] then SOME [] else NONE) /\
  (lex (SUC n) bs =
     if bs = [] then SOME []
     else case scan bs of
       NONE => NONE
     | SOME (t,rest) =>
         if allowed t rest /\ (bs = spell t ++ rest)
         then OPTION_MAP (CONS t) (lex n rest)
         else NONE)
End

Theorem nonempty_spell:
  !t rest. allowed t rest ==> spell t <> []
Proof
  Cases >> simp[spell_def,allowed_def]
QED

Theorem lex_complete:
  !ts n. canonical ts /\ LENGTH ts <= n ==> lex n (render ts) = SOME ts
Proof
  Induct >- (Cases >> simp[lex_def,render_def]) >>
  Cases_on `n` >> simp[canonical_def,render_def,lex_def] >> rpt strip_tac >>
  `spell h <> []` by metis_tac[nonempty_spell] >>
  simp[scan_complete]
QED

Theorem lex_sound:
  !n bs ts. lex n bs = SOME ts ==> canonical ts /\ render ts = bs
Proof
  Induct >> simp[lex_def] >> rpt gen_tac >>
  BasicProvers.EVERY_CASE_TAC >> fs[canonical_def,render_def] >> rw[] >>
  fs[canonical_def,render_def] >> metis_tac[]
QED

Theorem token_budget:
  !ts. canonical ts ==> LENGTH ts <= LENGTH (render ts)
Proof
  Induct >> simp[canonical_def,render_def] >> rpt strip_tac >>
  `spell h <> []` by metis_tac[nonempty_spell] >>
  Cases_on `spell h` >> fs[] >> decide_tac
QED

Theorem lex_exact:
  lex (LENGTH bs) bs = SOME ts <=> canonical ts /\ render ts = bs
Proof
  eq_tac >- metis_tac[lex_sound] >>
  rw[] >> simp[lex_complete,token_budget]
QED

Theorem render_unique:
  canonical xs /\ canonical ys /\ render xs = render ys ==> xs = ys
Proof
  metis_tac[lex_exact,optionTheory.SOME_11]
QED

(* Tree nodes retain delimiters. The first child is unprefixed and each
   subsequent child requires a single space. *)
Datatype:
  tree = Atom token | Empty | Group tree tree | More tree tree | Close
End

Datatype:
  phase = Term | Tail
End

Definition flatten_def:
  (flatten (Atom t) = [t]) /\
  (flatten Empty = [Mark 40; Mark 41]) /\
  (flatten (Group x xs) = Mark 40::(flatten x ++ flatten xs)) /\
  (flatten (More x xs) = Mark 32::(flatten x ++ flatten xs)) /\
  (flatten Close = [Mark 41])
End

Inductive reads:
  (!w r. reads Term (Word w::r) (Atom (Word w)) r) /\
  (!w r. reads Term (Quoted w::r) (Atom (Quoted w)) r) /\
  (!r. reads Term (Mark 40::Mark 41::r) Empty r) /\
  (!r. reads Tail (Mark 41::r) Close r) /\
  (!ts x mid xs r. reads Term ts x mid /\ reads Tail mid xs r ==>
    reads Term (Mark 40::ts) (Group x xs) r) /\
  (!ts x mid xs r. reads Term ts x mid /\ reads Tail mid xs r ==>
    reads Tail (Mark 32::ts) (More x xs) r)
End

Theorem reads_consumed:
  !mode ts x r. reads mode ts x r ==> ts = flatten x ++ r
Proof
  ho_match_mp_tac reads_ind >> rw[flatten_def] >> fs[]
QED

Theorem no_close:
  !ts x r. ~reads Term (Mark 41::ts) x r
Proof
  once_rewrite_tac[reads_cases] >> simp[]
QED

Theorem reads_unique:
  !mode ts x r. reads mode ts x r ==>
    !y s. reads mode ts y s ==> x = y /\ r = s
Proof
  ho_match_mp_tac reads_strongind >> rpt strip_tac >>
  pop_assum (mp_tac o ONCE_REWRITE_RULE [reads_cases]) >>
  simp[] >> rw[] >> fs[no_close] >> metis_tac[]
QED

Definition document_def:
  (document sep ts [] <=> ts = []) /\
  (document sep ts (x::xs) <=>
    (?tail. ts = Mark 40::tail) /\
    ?rest. reads Term ts x (sep ++ rest) /\ document sep rest xs)
End

Definition print_forms_def:
  (print_forms sep [] = []) /\
  (print_forms sep (x::xs) = flatten x ++ sep ++ print_forms sep xs)
End

Theorem document_consumed:
  !xs ts. document sep ts xs ==> ts = print_forms sep xs
Proof
  Induct >> simp[document_def,print_forms_def] >> rw[] >>
  metis_tac[reads_consumed,APPEND_ASSOC]
QED

Theorem document_unique:
  !xs ts ys. document sep ts xs /\ document sep ts ys ==> xs = ys
Proof
  Induct >> gen_tac >> Cases_on `ys` >> simp[document_def] >> rw[] >>
  imp_res_tac reads_unique >> fs[] >> metis_tac[]
QED

Definition height_def:
  (height (Atom t) = 0) /\
  (height Empty = 1) /\
  (height (Group x xs) = SUC (MAX (height x) (height xs))) /\
  (height (More x xs) = MAX (height x) (height xs)) /\
  (height Close = 0)
End

Definition decoded_def:
  decoded sep bs xs <=>
    (sep = [Mark 10] \/ sep = [Mark 10;Mark 10]) /\
    LENGTH bs <= 400000 /\ xs <> [] /\ EVERY (\x. height x <= 512) xs /\
    ?ts. lex (LENGTH bs) bs = SOME ts /\ document sep ts xs
End

Theorem decoded_unique:
  decoded sep bs xs /\ decoded sep bs ys ==> xs = ys
Proof
  simp[decoded_def] >> metis_tac[document_unique,optionTheory.SOME_11]
QED

Theorem decoded_roundtrip:
  decoded sep bs xs ==> render (print_forms sep xs) = bs
Proof
  simp[decoded_def,lex_exact] >> metis_tac[document_consumed]
QED

Theorem canonical_readback:
  (sep = [Mark 10] \/ sep = [Mark 10;Mark 10]) /\
  xs <> [] /\ EVERY (\x. height x <= 512) xs /\
  document sep (print_forms sep xs) xs /\ canonical (print_forms sep xs) /\
  LENGTH (render (print_forms sep xs)) <= 400000 ==>
  decoded sep (render (print_forms sep xs)) xs
Proof
  rw[decoded_def,lex_exact] >> metis_tac[]
QED

val _ = export_theory();
