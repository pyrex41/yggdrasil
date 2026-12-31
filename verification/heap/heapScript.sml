open HolKernel Parse boolLib bossLib listTheory alistTheory preservationTheory;
val _ = new_theory "heap";

(* A small, executable model of the identity-bearing part of the boot store.
   References are stable numeric identities.  The relation deliberately
   compares cells by identity rather than by their position in an allocator
   or by the order in which an image happened to enumerate them. *)
Datatype:
  hstate = <| cells : num -> datum option;
             aliases : (num # num) list |>
End

Definition cell_def:
  cell r h = h.cells r
End

Definition alias_target_def:
  alias_target r xs = case ALOOKUP xs r of NONE => r | SOME q => q
End

Definition aliases_well_formed_def:
  aliases_well_formed xs <=>
    ALL_DISTINCT (MAP FST xs) /\
    EVERY (\p. FST p <> SND p) xs
End

(* roots is the finite set of references a client may observe.  Equal cells
   at each root and equal alias targets are enough for identity observations.
   The relation also carries the alias table itself, since aliases are part of
   the continuation state and can be inspected by a callback. *)
Definition heap_rel_def:
  heap_rel roots a b <=>
    a.aliases = b.aliases /\
    !r. MEM r roots ==> cell r a = cell r b
End

Theorem heap_rel_refl:
  !roots h. heap_rel roots h h
Proof
  simp[heap_rel_def]
QED

Theorem heap_rel_sym:
  !roots a b. heap_rel roots a b ==> heap_rel roots b a
Proof
  simp[heap_rel_def] >> metis_tac[]
QED

Theorem heap_rel_trans:
  !roots a b c. heap_rel roots a b /\ heap_rel roots b c ==>
    heap_rel roots a c
Proof
  simp[heap_rel_def] >> metis_tac[]
QED

Definition heap_write_def:
  heap_write r v h = h with cells := (\q. if q = r then SOME v else h.cells q)
End

Theorem heap_write_same:
  !roots h r v. heap_rel roots h h ==>
    heap_rel roots (heap_write r v h) (heap_write r v h)
Proof
  simp[heap_rel_def,heap_write_def]
QED

Theorem heap_write_related:
  !roots a b r v.
    heap_rel roots a b ==>
    heap_rel roots (heap_write r v a) (heap_write r v b)
Proof
  simp[heap_rel_def,heap_write_def,cell_def] >> metis_tac[]
QED

(* A write outside the reachable roots cannot change the relation.  This is
   the identity-preserving mutation lemma used when an initializer allocates
   or fills a dormant cell. *)
Theorem heap_write_unreachable:
  !roots a b r v.
    heap_rel roots a b /\ ~MEM r roots ==>
    heap_rel roots (heap_write r v a) b
Proof
  simp[heap_rel_def,heap_write_def,cell_def] >> metis_tac[]
QED

Theorem heap_write_observed:
  !roots a b r v.
    heap_rel roots a b /\ MEM r roots ==>
    heap_rel (r::roots) (heap_write r v a) (heap_write r v b)
Proof
  simp[heap_rel_def,heap_write_def,cell_def] >> metis_tac[]
QED

(* Installing an alias changes only the alias metadata.  A relation can be
   extended when both images install the same mapping. *)
Definition install_alias_def:
  install_alias x y h = h with aliases := (x,y)::h.aliases
End

Theorem install_alias_related:
  !roots a b x y.
    heap_rel roots a b ==>
    heap_rel roots (install_alias x y a) (install_alias x y b)
Proof
  rpt strip_tac >> fs[heap_rel_def,install_alias_def,cell_def] >> metis_tac[]
QED

Theorem alias_target_installed:
  !xs x y. alias_target x ((x,y)::xs) = y
Proof
  simp[alias_target_def]
QED

Theorem alias_target_irrelevant:
  !xs x y r. r <> x ==> alias_target r ((x,y)::xs) = alias_target r xs
Proof
  simp[alias_target_def] >> metis_tac[]
QED

(* The relation used by boot-state proofs is strengthened with identity
   preservation.  Existing observable fields remain governed by
   boot_state_rel. *)
Definition boot_heap_rel_def:
  boot_heap_rel idx see keep roots s t <=>
    boot_state_rel idx see keep s t /\
    heap_rel roots
      (<| cells := \r. ALOOKUP s.shared.heap r;
          aliases := s.shared.aliases |>)
      (<| cells := \r. ALOOKUP t.shared.heap r;
          aliases := t.shared.aliases |>)
End

Theorem boot_heap_rel_refl:
  !idx see keep roots s. boot_heap_rel idx see keep roots s s
Proof
  simp[boot_heap_rel_def,boot_state_rel_def,heap_rel_def,cell_def]
QED


(* A partial correspondence need only be injective on live addresses.
   Proc payloads are opaque numeric captures in this model. *)
Definition relocate_def:
  (relocate f (Ref r) = Ref (f r)) /\
  (relocate f (Scalar x) = Scalar x) /\
  (relocate f (Proc b n env) = Proc b n env)
End

Definition corresponds_def:
  corresponds live f a b <=>
    (!r q. live r /\ live q /\ f r = f q ==> r = q) /\
    (!r. live r ==> b.cells (f r) = OPTION_MAP (relocate f) (a.cells r))
End

Theorem related_mutation:
  corresponds live f a b /\ live r ==>
  corresponds live f (heap_write r v a) (heap_write (f r) (relocate f v) b)
Proof
  rw[corresponds_def,heap_write_def] >> BasicProvers.EVERY_CASE_TAC >> fs[] >> metis_tac[]
QED

Theorem fresh_allocation:
  corresponds live f a b /\ ~live r /\ a.cells r = NONE /\ b.cells (f r) = NONE /\
  (!q. live q ==> f q <> f r) ==>
  corresponds (\q. live q \/ q = r) f
    (heap_write r v a) (heap_write (f r) (relocate f v) b)
Proof
  rw[corresponds_def,heap_write_def] >> BasicProvers.EVERY_CASE_TAC >> fs[] >> metis_tac[]
QED

Theorem hidden_allocation:
  corresponds live f a b /\ ~live r ==>
  corresponds live f (heap_write r v a) b
Proof
  rw[corresponds_def,heap_write_def] >> BasicProvers.EVERY_CASE_TAC >> fs[] >> metis_tac[]
QED

val _ = export_theory();
