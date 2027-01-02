(* The closed profile: an accepted program runs the same without the kernel.
   Assumptions and scope are in README.md. *)
open HolKernel Parse boolLib bossLib listTheory alistTheory pairTheory
     optionTheory pred_setTheory arithmeticTheory stringTheory combinTheory
     closedModelTheory;
val _ = new_theory "closed";
val rveq = rpt BasicProvers.VAR_EQ_TAC;

(* -------------------- values stay clean, calls stay inside -------------------- *)

Definition ext_def:
  ext c d <=>
    d.names = c.names /\ d.prims = c.prims /\ d.writes = c.writes /\
    d.shared = c.shared /\ c.assigned SUBSET d.assigned /\
    !f n. c.ready f = SOME n ==> d.ready f = SOME n
End

Theorem ok_mono:
  (!e c sc d. ok c sc e /\ ext c d ==> ok d sc e) /\
  (!es c sc d. oks c sc es /\ ext c d ==> oks d sc es)
Proof
  ho_match_mp_tac (fetch "closedModel" "exp_induction") >> rw[ok_def] >>
  TRY (res_tac >> NO_TAC) >> fs[ext_def,SUBSET_DEF]
QED

Theorem clean_mono:
  (!v c d. clean c v /\ ext c d ==> clean d v) /\
  (!env c d. cleans c env /\ ext c d ==> cleans d env) /\
  (!xv c d. clean2 c xv /\ ext c d ==> clean2 d xv)
Proof
  ho_match_mp_tac (fetch "closedModel" "val_induction") >> rw[clean_def] >>
  TRY (res_tac >> NO_TAC) >> TRY (imp_res_tac ok_mono >> NO_TAC) >>
  fs[ext_def]
QED

Theorem cleans_lookup:
  !env x v. cleans c env /\ ALOOKUP env x = SOME v ==> clean c v
Proof
  Induct >> simp[FORALL_PROD,clean_def] >> rw[] >> metis_tac[]
QED

Theorem cleans_zip:
  !ps vs. LENGTH ps = LENGTH vs /\ EVERY (clean c) vs ==> cleans c (ZIP (ps,vs))
Proof
  Induct >> Cases_on `vs` >> simp[clean_def]
QED

Theorem scope_lookup:
  !env x. MEM x (MAP FST env) ==> ?v. ALOOKUP env x = SOME v
Proof
  Induct >> simp[FORALL_PROD] >> rw[]
QED

Theorem sealed_names[local]:
  sealed c E S' ==>
  !f. f NOTIN c.names ==> ALOOKUP E f = NONE /\ ALOOKUP S' f = NONE
Proof
  rewrite_tac[sealed_def] >> strip_tac >>
  qpat_x_assum `!f n. _` kall_tac >> metis_tac[]
QED

(* Applying a clean value reaches checked code or fails, alike in both. *)
Theorem act_same:
  !c E S' f v. sealed c E S' /\ clean c f /\ clean c v ==>
  act S' f v = act E f v /\
  (act E f v = Bad \/
   ?env b. act E f v = Run env b /\ ok c (MAP FST env) b /\ cleans c env)
Proof
  rpt gen_tac >> strip_tac >> drule sealed_names >> strip_tac >>
  Cases_on `f` >> fs[act_def,clean_def] >>
  rename1 `Atom l` >> Cases_on `l` >> fs[act_def,clean_def] >>
  res_tac >> simp[]
QED

Definition same_def:
  same c good (r1,(t1,w1)) (r2,(t2,w2)) <=>
    r1 = Out \/
    (r1 = r2 /\ w1 = w2 /\ agree c t1 t2 /\
     case r1 of Val v => good v | Err e => clean c e
              | Stuck => F | Out => T | Timeout => T)
End

Theorem same_out[local,simp]:
  same c good (Out,s) x
Proof
  PairCases_on `s` >> PairCases_on `x` >> simp[same_def]
QED

Theorem agree_update:
  agree c t t' /\ clean c v ==> agree c ((g =+ SOME v) t) ((g =+ SOME v) t')
Proof
  rw[agree_def,APPLY_UPDATE_THM] >> BasicProvers.EVERY_CASE_TAC >> fs[] >> res_tac >> fs[] >>
  metis_tac[]
QED

Theorem swap_simple[local]:
  (swap sc (Lit l) e' <=> e' = Lit l) /\
  (swap sc (Var x) e' <=> e' = Var x) /\
  (swap sc (Prim p es) e' <=> e' = Prim p es) /\
  (swap sc (Call f es) e' <=> e' = Call f es) /\
  (swap sc (App a b) e' <=> e' = App a b) /\
  (swap sc (Thaw a) e' <=> e' = Thaw a) /\
  (swap sc (Let x a b) e' <=> e' = Let x a b) /\
  (swap sc (Lam x b) e' <=> e' = Lam x b) /\
  (swap sc (Freeze b) e' <=> e' = Freeze b) /\
  (swap sc (Set g a) e' <=> e' = Set g a) /\
  (swap sc (Value g) e' <=> e' = Value g) /\
  (swap sc (MatchFail f) e' <=> e' = MatchFail f)
Proof
  rpt conj_tac >> simp[Once swap_cases] >> metis_tac[]
QED

Theorem swap_refl[local]:
  !sc e. swap sc e e
Proof
  simp[swap_rules]
QED

Theorem port_ok_here[local]:
  port_ok c P ==>
  (!p vs w. c.prims p = SOME (LENGTH vs) /\ EVERY (clean c) vs ==>
     case FST (P p vs w) of
     | Val v => clean c v | Err e => clean c e | Out => T
     | Stuck => F | Timeout => F) /\
  (!v w. clean c v ==> P "absvector?" [v] w = (Val (Atom (LBool F)),w)) /\
  (!v w e. clean c v ==> FST (P "str" [v] w) <> Err e)
Proof
  rw[port_ok_def] >>
  first_x_assum (qspecl_then [`c.ready`,`c.assigned`] mp_tac) >>
  `c with <|ready := c.ready; assigned := c.assigned|> = c`
    by simp[fetch "closedModel" "ctxt_component_equality"] >> simp[]
QED

(* The two evaluations of a subexpression, and every way they can end. *)
fun both tm =
  first_x_assum (qspecl_then tm mp_tac) >> simp[swap_refl] >>
  qmatch_goalsub_abbrev_tac `same c _ x1 x2 ==> _` >>
  PairCases_on `x1` >> PairCases_on `x2` >>
  rpt (qpat_x_assum `Abbrev _` (assume_tac o GSYM o
         REWRITE_RULE [markerTheory.Abbrev_def])) >>
  strip_tac >> Cases_on `x10` >> fs[same_def] >> rveq >> fs[same_def];

(* Apply a clean value to a clean value. *)
val apply =
  qmatch_goalsub_rename_tac `act_CASE (act E f v)` >>
  qspecl_then [`c`,`E`,`S'`,`f`,`v`] mp_tac act_same >> simp[] >> strip_tac;

fun start names =
  qx_genl_tac names >> simp[swap_simple] >> TRY (PairCases_on `s`) >>
  rpt strip_tac >> rveq >> fs[ok_def] >> simp[eval_def];

Theorem lockstep:
  (!P full E k env e (s:(string -> val option) # 'w). full ==>
     !c S' e' t'.
       port_ok c P /\ sealed c E S' /\ agree c (FST s) t' /\
       swap (MAP FST env) e e' /\ ok c (MAP FST env) e' /\ cleans c env ==>
       same c (clean c) (eval P full E k env e s)
                        (eval P F S' k env e' (t',SND s))) /\
  (!P full E k env es (s:(string -> val option) # 'w). full ==>
     !c S' t'.
       port_ok c P /\ sealed c E S' /\ agree c (FST s) t' /\
       oks c (MAP FST env) es /\ cleans c env ==>
       same c (\vs. EVERY (clean c) vs /\ LENGTH vs = LENGTH es)
              (evals P full E k env es s) (evals P F S' k env es (t',SND s)))
Proof
  ho_match_mp_tac eval_ind >> rpt conj_tac
  >- ((* Lit *) start [`P`,`full`,`E`,`k`,`env`,`l`,`t`,`w`] >>
      fs[same_def,clean_def])
  >- ((* Var *) start [`P`,`full`,`E`,`k`,`env`,`x`,`t`,`w`] >>
      imp_res_tac scope_lookup >> simp[same_def] >>
      metis_tac[cleans_lookup])
  >- ((* Prim *) start [`P`,`full`,`E`,`k`,`env`,`p`,`es`,`s`] >>
      both [`c`,`S'`,`t'`] >>
      qmatch_goalsub_rename_tac `P p vs w1` >>
      `case FST (P p vs w1) of
       | Val v => clean c v | Err e => clean c e | Out => T
       | Stuck => F | Timeout => F`
        by (drule port_ok_here >> strip_tac >> first_x_assum irule >> simp[]) >>
      Cases_on `P p vs w1` >> Cases_on `q` >> fs[same_def])
  >- ((* Call *) start [`P`,`full`,`E`,`k`,`env`,`f`,`es`,`s`] >>
      both [`c`,`S'`,`t'`] >>
      `?ps b b'. ALOOKUP E f = SOME (ps,b) /\ ALOOKUP S' f = SOME (ps,b') /\
                 LENGTH ps = LENGTH es /\ swap ps b b' /\ ok c ps b'`
        by (fs[sealed_def] >> res_tac >> simp[]) >>
      fs[] >> Cases_on `k = 0` >> fs[same_def] >>
      first_x_assum irule >> simp[MAP_ZIP,cleans_zip])
  >- ((* App *) start [`P`,`full`,`E`,`k`,`env`,`a`,`b`,`s`] >>
      both [`c`,`S'`,`a`,`t'`] >>
      both [`c`,`S'`,`b`,`x21`] >>
      apply >> fs[same_def,clean_def] >>
      Cases_on `k = 0` >> fs[same_def] >>
      first_x_assum irule >> simp[swap_refl])
  >- ((* Thaw *) start [`P`,`full`,`E`,`k`,`env`,`a`,`s`] >>
      both [`c`,`S'`,`a`,`t'`] >>
      qmatch_goalsub_rename_tac `val_CASE v` >>
      Cases_on `v` >> fs[same_def,clean_def] >>
      Cases_on `k = 0` >> fs[same_def] >>
      first_x_assum irule >> simp[swap_refl])
  >- ((* If *) start [`P`,`full`,`E`,`k`,`env`,`a`,`b`,`d`,`s`] >>
      `(?a' b' d'. e' = If a' b' d' /\ swap (MAP FST env) a a' /\
                   swap (MAP FST env) b b' /\ swap (MAP FST env) d d') \/
       (?x. a = Prim "absvector?" [Var x] /\ MEM x (MAP FST env) /\
            swap (MAP FST env) d e')`
        by (qpat_x_assum `swap _ _ _` (strip_assume_tac o
              ONCE_REWRITE_RULE [swap_cases]) >> fs[swap_refl])
      >- (rveq >> fs[ok_def] >> simp[eval_def] >>
          both [`c`,`S'`,`a'`,`t'`] >>
          qmatch_asmsub_rename_tac `clean c v` >>
          Cases_on `v` >> simp[same_def,clean_def] >>
          rename1 `Atom l` >>
          Cases_on `l` >> simp[same_def,clean_def] >>
          rename1 `LBool bb` >>
          Cases_on `bb` >> fs[])
      >> rveq >> imp_res_tac scope_lookup >> imp_res_tac cleans_lookup >>
      drule port_ok_here >> strip_tac >> fs[eval_def])
  >- ((* Let *) start [`P`,`full`,`E`,`k`,`env`,`x`,`a`,`b`,`s`] >>
      both [`c`,`S'`,`a`,`t'`] >>
      first_x_assum irule >> simp[swap_refl,clean_def])
  >- ((* Lam *) start [`P`,`full`,`E`,`k`,`env`,`x`,`b`,`s`] >>
      fs[same_def,clean_def])
  >- ((* Freeze *) start [`P`,`full`,`E`,`k`,`env`,`b`,`s`] >>
      fs[same_def,clean_def])
  >- ((* Trap *) start [`P`,`full`,`E`,`k`,`env`,`a`,`h`,`s`] >>
      `e' = Trap a h \/
       (?x. a = Prim "str" [Var x] /\ MEM x (MAP FST env) /\ e' = a)`
        by (qpat_x_assum `swap _ _ _` (strip_assume_tac o
              ONCE_REWRITE_RULE [swap_cases]) >> fs[])
      >- (rveq >> fs[ok_def] >> simp[eval_def] >>
          both [`c`,`S'`,`a`,`t'`] >>
          both [`c`,`S'`,`h`,`x21`] >>
          apply >> fs[same_def,clean_def] >>
          Cases_on `k = 0` >> fs[same_def] >>
          first_x_assum irule >> simp[swap_refl])
      >> rveq >> both [`c`,`S'`,`Prim "str" [Var x]`,`t'`] >>
      imp_res_tac scope_lookup >> imp_res_tac cleans_lookup >>
      drule port_ok_here >> strip_tac >>
      rename1 `ALOOKUP env x = SOME u` >>
      qpat_x_assum `!v w e. clean c v ==> _` (qspecl_then [`u`,`s1`] mp_tac) >>
      fs[eval_def] >> Cases_on `P "str" [u] s1` >> Cases_on `q` >> fs[])
  >- ((* Set *) start [`P`,`full`,`E`,`k`,`env`,`g`,`a`,`s`] >>
      both [`c`,`S'`,`a`,`t'`] >> metis_tac[agree_update])
  >- ((* Value *) start [`P`,`full`,`E`,`k`,`env`,`g`,`t`,`w`] >>
      `t g <> NONE /\ t' g = t g /\ !v. t g = SOME v ==> clean c v`
        by metis_tac[agree_def] >>
      Cases_on `t g` >> fs[same_def])
  >- ((* MatchFail *) start [`P`,`full`,`E`,`k`,`env`,`f`,`s`] >>
      simp[same_def])
  >- ((* [] *) start [`P`,`full`,`E`,`k`,`env`,`s`] >> simp[same_def])
  >> (* :: *) start [`P`,`full`,`E`,`k`,`env`,`e`,`es`,`s`] >>
  both [`c`,`S'`,`e`,`t'`] >> both [`c`,`S'`,`x21`]
QED

(* ------------------------------ programs ------------------------------ *)

Theorem agree_ext[local]:
  ext c d /\ agree c t t' /\
  (!g. g IN d.assigned ==> g IN d.shared /\ t g <> NONE) ==>
  agree d t t'
Proof
  rpt strip_tac >> `d.shared = c.shared` by fs[ext_def] >>
  fs[agree_def] >> rpt strip_tac >>
  `clean c v` by (first_x_assum irule >> metis_tac[]) >>
  imp_res_tac clean_mono
QED

Theorem agree_after[local]:
  !P full E k c e s v t t' w.
  agree c t t' /\ ok c [] e /\ c.writes SUBSET c.shared /\
  eval P full E k [] e s = (Val v,(t,w)) ==>
  agree (after c e) t t'
Proof
  rpt gen_tac >> Cases_on `?g a. e = Set g a`
  >- (fs[] >> PairCases_on `s` >> simp[ok_def,eval_def,after_def] >>
      strip_tac >> match_mp_tac (GEN_ALL agree_ext) >> qexists_tac `c` >>
      simp[ext_def] >>
      Cases_on `eval P full E k [] a (s0,s1)` >> PairCases_on `r` >>
      Cases_on `q` >> fs[] >> rveq >>
      fs[SUBSET_DEF,agree_def,APPLY_UPDATE_THM] >> rw[] >>
      res_tac >> fs[] >> metis_tac[])
  >> Cases_on `e` >> fs[after_def]
QED

Theorem port_ok_any[local]:
  port_ok c P ==>
  port_ok (c with ready := rd) P /\ port_ok (c with assigned := a) P
Proof
  simp[port_ok_def] >> metis_tac[]
QED

Theorem after_same[local]:
  (after c e).writes = c.writes /\ (after c e).shared = c.shared /\
  (port_ok c P ==> port_ok (after c e) P)
Proof
  Cases_on `e` >> simp[after_def,port_ok_any]
QED

Theorem programs:
  !forms E k c t t' w.
    port_ok c P /\ c.writes SUBSET c.shared /\
    (!x t g. g IN c.shared ==> sg x t g = t g) /\
    agree c t t' /\ accept c E S' forms ==>
    FST (run_full P sg E k forms (t,w)) = Out \/
    ?r t1 t2 w1. run_full P sg E k forms (t,w) = (r,(t1,w1)) /\
                 run_slice P S' k forms (t',w) = (r,(t2,w1)) /\ r <> Stuck
Proof
  Induct >- simp[run_full_def,run_slice_def] >>
  qx_gen_tac `form` >> rpt strip_tac >> Cases_on `form`
  >- ((* Def *) fs[run_full_def,run_slice_def,accept_def] >>
      first_x_assum drule_all >> simp[])
  >- ((* Sig *) fs[run_full_def,run_slice_def,accept_def] >>
      `agree c (sg s t) t'`
        by (qpat_x_assum `agree _ _ _` mp_tac >> simp[agree_def] >>
            metis_tac[]) >>
      first_x_assum drule_all >> simp[])
  >> (* Expr *) fs[accept_def] >>
  qabbrev_tac `d = c with ready := rd` >>
  `port_ok d P` by simp[port_ok_any,Abbr`d`] >>
  `agree d t t'`
    by (match_mp_tac (GEN_ALL agree_ext) >> qexists_tac `c` >>
        simp[Abbr`d`,ext_def] >> fs[agree_def]) >>
  qspecl_then [`P`,`T`,`E`,`k`,`[]`,`e`,`(t,w)`] mp_tac (CONJUNCT1 lockstep) >>
  simp[] >>
  disch_then (qspecl_then [`d`,`S'`,`e`,`t'`] mp_tac) >>
  simp[swap_refl,clean_def] >>
  simp[run_full_def,run_slice_def] >>
  Cases_on `eval P T E k [] e (t,w)` >>
  Cases_on `eval P F S' k [] e (t',w)` >>
  PairCases_on `r` >> PairCases_on `r'` >> strip_tac >>
  Cases_on `q` >> fs[same_def] >> rveq >> fs[] >>
  rename1 `eval P T E k [] e (t,w) = (Val u,r0,r1)` >>
  `agree (after d e) r0 r'0`
    by (qspecl_then [`P`,`T`,`E`,`k`,`d`,`e`,`(t,w)`,`u`,`r0`,`r'0`,`r1`]
          mp_tac agree_after >> simp[] >> simp[Abbr`d`]) >>
  first_x_assum match_mp_tac >> qexists_tac `after d e` >>
  simp[after_same] >> simp[Abbr`d`]
QED

(* ------------------------------ the theorem ------------------------------ *)

(* kernel  every function of the full kernel
   kept    those in the slice, three of them replaced
   Nothing is ready or assigned at the start but the constants. *)
Theorem closed_profile:
  port_ok c P /\ c.writes SUBSET c.shared /\
  (!x t g. g IN c.shared ==> sg x t g = t g) /\
  agree c t t' /\
  accept c kernel (kept ++ defs program) program ==>
  !k. FST (run_full P sg kernel k program (t,w)) <> Out ==>
      ?r t1 t2 w1.
        run_full P sg kernel k program (t,w) = (r,(t1,w1)) /\
        run_slice P (kept ++ defs program) k program (t',w) = (r,(t2,w1)) /\
        r <> Stuck
Proof
  rpt strip_tac >> drule_all programs >>
  disch_then (qspecl_then [`k`,`w`] mp_tac) >> simp[]
QED

(* A result does not depend on the bound, once the bound is large enough. So
   "the run finishes with r" makes sense: some bound gives r, not Timeout. *)
(* Split on the result of the first evaluation in the goal with bound k. *)
fun split (g as (asl,w)) =
  let
    val fvs = free_varsl (w::asl)
    fun here t =
      let val (f,args) = strip_comb t
      in mem (fst (dest_const f)) ["eval","evals"] andalso
         term_to_string (el 4 args) = "k" andalso
         all (C (op_mem aconv) fvs) (free_vars t)
      end handle HOL_ERR _ => false
  in
    (Cases_on [ANTIQUOTE (find_term here w)] >> Cases_on `q` >> fs[]) g
  end;

Theorem more_calls:
  (!P full E k env e (s:(string -> val option) # 'w).
     FST (eval P full E k env e s) <> Timeout ==>
     !j. k <= j ==> eval P full E j env e s = eval P full E k env e s) /\
  (!P full E k env es (s:(string -> val option) # 'w).
     FST (evals P full E k env es s) <> Timeout ==>
     !j. k <= j ==> evals P full E j env es s = evals P full E k env es s)
Proof
  ho_match_mp_tac eval_ind >> rpt conj_tac >> rpt gen_tac >> TRY strip_tac >>
  simp[eval_def] >> rpt split >> rw[] >> fs[] >>
  BasicProvers.EVERY_CASE_TAC >> fs[]
QED

val _ = export_theory();
