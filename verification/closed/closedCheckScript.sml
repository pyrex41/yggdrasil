(* The rules as a program that HOL4 can run, and a proof that its answer is
   right. It is given, for each expression, the functions newly reached. A
   wrong list makes it refuse. *)
open HolKernel Parse boolLib bossLib listTheory alistTheory pairTheory
     optionTheory pred_setTheory stringTheory closedModelTheory closedTheory;
val _ = new_theory "closedCheck";

Definition ctx_def:
  ctx n p w sh rd asg =
    <| names := set n; prims := ALOOKUP p; writes := set w;
       shared := set sh; ready := ALOOKUP rd; assigned := set asg |>
End

Definition okb_def:
  okb n p w rd asg sc (Lit l) = (case l of LSym f => ~MEM f n | _ => T) /\
  okb n p w rd asg sc (Var x) = MEM x sc /\
  okb n p w rd asg sc (Prim f es) =
    (ALOOKUP p f = SOME (LENGTH es) /\ okbs n p w rd asg sc es) /\
  okb n p w rd asg sc (Call f es) =
    (ALOOKUP rd f = SOME (LENGTH es) /\ okbs n p w rd asg sc es) /\
  okb n p w rd asg sc (App a b) =
    (okb n p w rd asg sc a /\ okb n p w rd asg sc b) /\
  okb n p w rd asg sc (Thaw a) = okb n p w rd asg sc a /\
  okb n p w rd asg sc (If a b d) =
    (okb n p w rd asg sc a /\ okb n p w rd asg sc b /\
     okb n p w rd asg sc d) /\
  okb n p w rd asg sc (Let x a b) =
    (okb n p w rd asg sc a /\ okb n p w rd asg (x::sc) b) /\
  okb n p w rd asg sc (Lam x b) = okb n p w rd asg (x::sc) b /\
  okb n p w rd asg sc (Freeze b) = okb n p w rd asg sc b /\
  okb n p w rd asg sc (Trap a h) =
    (okb n p w rd asg sc a /\ okb n p w rd asg sc h) /\
  okb n p w rd asg sc (Set g a) = (MEM g w /\ okb n p w rd asg sc a) /\
  okb n p w rd asg sc (Value g) = MEM g asg /\
  okb n p w rd asg sc (MatchFail f) = T /\
  okbs n p w rd asg sc [] = T /\
  okbs n p w rd asg sc (e::es) =
    (okb n p w rd asg sc e /\ okbs n p w rd asg sc es)
End

Theorem okb_ok:
  (!e n p w rd asg sc.
     okb n p w rd asg sc e = ok (ctx n p w sh rd asg) sc e) /\
  (!es n p w rd asg sc.
     okbs n p w rd asg sc es = oks (ctx n p w sh rd asg) sc es)
Proof
  ho_match_mp_tac (fetch "closedModel" "exp_induction") >>
  rw[okb_def,ok_def] >> simp[ctx_def] >>
  BasicProvers.CASE_TAC >> simp[]
QED

Definition swapb_def:
  swapb sc e e' <=>
    e = e' \/
    case e of
    | If a b d =>
        (case a of
         | Prim q [Var x] => q = "absvector?" /\ MEM x sc /\ swapb sc d e'
         | _ => F) \/
        (case e' of
         | If a' b' d' => a = a' /\ b = b' /\ swapb sc d d'
         | _ => F)
    | Trap (Prim q [Var x]) h =>
        q = "str" /\ MEM x sc /\ e' = Prim "str" [Var x]
    | _ => F
Termination
  WF_REL_TAC `measure (exp_size o FST o SND)`
End

Theorem swapb_swap:
  !sc e e'. swapb sc e e' ==> swap sc e e'
Proof
  ho_match_mp_tac swapb_ind >> rpt gen_tac >> strip_tac >>
  simp[Once swapb_def] >> strip_tac >- simp[swap_rules] >>
  BasicProvers.EVERY_CASE_TAC >> fs[] >> metis_tac[swap_rules]
QED

Definition row_def:
  row n p w rd asg D S' (f,(k:num)) =
    case ALOOKUP D f of
    | NONE => F
    | SOME (ps,b) =>
        (case ALOOKUP S' f of
         | NONE => F
         | SOME (ps',b') => ps = ps' /\ LENGTH ps = k /\ swapb ps b b' /\
                            okb n p w rd asg ps b')
End

Definition check_def:
  check n p w rd asg D S' cert [] = T /\
  check n p w rd asg D S' cert (Def f ps b::fs) =
    (ALOOKUP D f = NONE /\ MEM f n /\
     check n p w rd asg ((f,(ps,b))::D) S' cert fs) /\
  check n p w rd asg D S' cert (Sig x::fs) =
    check n p w rd asg D S' cert fs /\
  check n p w rd asg D S' cert (Expr e::fs) =
    case cert of
    | [] => F
    | new::cert =>
        EVERY (row n p w (rd ++ new) asg D S') (rd ++ new) /\
        okb n p w (rd ++ new) asg [] e /\
        check n p w (rd ++ new)
          (case e of Set g a => g::asg | _ => asg) D S' cert fs
End

Theorem check_accept:
  !forms cert rd asg D.
    check n p w rd asg D S' cert forms /\
    (!f. ALOOKUP rest f <> NONE ==> MEM f n) /\
    (!f. ALOOKUP D f <> NONE ==> MEM f n) /\
    (!f. ALOOKUP S' f <> NONE ==> MEM f n) /\
    (!f. MEM f (MAP FST (defs forms)) ==> ALOOKUP rest f = NONE) ==>
    accept (ctx n p w sh rd asg) (D ++ rest) S' forms
Proof
  Induct >- simp[accept_def] >>
  qx_gen_tac `form` >> rpt strip_tac >> Cases_on `form`
  >- ((* Def *) fs[check_def,accept_def,defs_def] >>
      simp[ALOOKUP_APPEND] >>
      first_x_assum (qspecl_then [`cert`,`rd`,`asg`,`(s,(l,e))::D`] mp_tac) >>
      simp[] >> disch_then irule >> rw[] >> rw[])
  >- ((* Sig *) fs[check_def,accept_def,defs_def] >> metis_tac[])
  >> (* Expr *) fs[check_def,accept_def,defs_def] >>
  Cases_on `cert` >> fs[] >>
  qexists_tac `ALOOKUP (rd ++ h)` >>
  `ctx n p w sh rd asg with ready := ALOOKUP (rd ++ h) =
   ctx n p w sh (rd ++ h) asg` by simp[ctx_def] >>
  simp[] >> rpt conj_tac
  >- simp[ctx_def,ALOOKUP_APPEND]
  >- ((* sealed *) simp[sealed_def] >> rpt conj_tac
      >- (simp[ctx_def,ALOOKUP_APPEND] >> rw[] >>
          BasicProvers.EVERY_CASE_TAC >> fs[] >> metis_tac[NOT_SOME_NONE])
      >- (simp[ctx_def] >> metis_tac[]) >>
      rpt strip_tac >>
      `MEM (f,n') (rd ++ h)` by
        (irule ALOOKUP_MEM >> fs[ctx_def]) >>
      `row n p w (rd ++ h) asg D S' (f,n')`
        by (qpat_x_assum `EVERY _ rd` mp_tac >>
            qpat_x_assum `EVERY _ h` mp_tac >> fs[EVERY_MEM]) >>
      fs[row_def] >> BasicProvers.EVERY_CASE_TAC >> fs[] >>
      simp[ALOOKUP_APPEND] >> imp_res_tac swapb_swap >> simp[] >>
      metis_tac[GEN_ALL okb_ok])
  >- metis_tac[GEN_ALL okb_ok]
  >> first_x_assum (qspecl_then
       [`t`,`rd ++ h`,`case e of Set g a => g::asg | _ => asg`,`D`] mp_tac) >>
  simp[] >>
  `ctx n p w sh (rd ++ h) (case e of Set g a => g::asg | _ => asg) =
   after (ctx n p w sh (rd ++ h) asg) e`
    by (Cases_on `e` >> simp[after_def,ctx_def]) >>
  simp[]
QED

Theorem names_listed[local]:
  !l f. EVERY (\(f,d). MEM f n) l /\ ALOOKUP l f <> NONE ==> MEM f n
Proof
  Induct >> simp[FORALL_PROD] >> rw[] >>
  BasicProvers.EVERY_CASE_TAC >> fs[]
QED

(* The theorem for a program that passes. `rest` is everything else in the
   full kernel. It may be anything that uses only the listed names. *)
Theorem checked:
  check n p w [] consts kernel (kept ++ defs program) cert program /\
  EVERY (\(f,d). MEM f n) (kernel ++ kept ++ defs program) /\
  EVERY (\g. MEM g sh) w
  ==>
  port_ok (ctx n p w sh [] consts) P /\
  (!x t g. MEM g sh ==> sg x t g = t g) /\
  agree (ctx n p w sh [] consts) t t' /\
  (!f. ALOOKUP rest f <> NONE ==> MEM f n) /\
  (!f. MEM f (MAP FST (defs program)) ==> ALOOKUP rest f = NONE)
  ==>
  !k. FST (run_full P sg (kernel ++ rest) k program (t,w0)) <> Out ==>
      ?r t1 t2 w1.
        run_full P sg (kernel ++ rest) k program (t,w0) = (r,(t1,w1)) /\
        run_slice P (kept ++ defs program) k program (t',w0) = (r,(t2,w1)) /\
        r <> Stuck
Proof
  rpt strip_tac >>
  match_mp_tac (MP_CANON (GEN_ALL closed_profile)) >> simp[] >>
  qexists_tac `ctx n p w sh [] consts` >> simp[] >>
  rpt conj_tac
  >- (fs[ctx_def,SUBSET_DEF,EVERY_MEM])
  >- fs[ctx_def]
  >> match_mp_tac (GEN_ALL check_accept) >> qexists_tac `cert` >> simp[] >>
  fs[] >> metis_tac[names_listed,EVERY_APPEND]
QED

val _ = export_theory();
