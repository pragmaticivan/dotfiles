module payouts {
  const WORKERS: Set[int]
  type Step = Idle | Selected | Claimed | Sent | Finished
  type State = { status: str, pc: int -> Step, sent: Set[int] }
  var state: State

  action init = state' = { status: "pending", pc: WORKERS.mapBy(_ => Idle), sent: Set() }

  action selectPending(w) = all {
    state.pc.get(w) == Idle, state.status == "pending",
    state' = { ...state, pc: state.pc.set(w, Selected) } }
  action updateClaimed(w) = all {
    state.pc.get(w) == Selected,
    state' = { ...state, status: "claimed", pc: state.pc.set(w, Claimed) } }
  action sendTransfer(w) = all {
    state.pc.get(w) == Claimed,
    state' = { ...state, sent: state.sent.union(Set(w)), pc: state.pc.set(w, Sent) } }
  action finish(w) = all {
    state.pc.get(w) == Sent,
    state' = { ...state, status: "paid", pc: state.pc.set(w, Finished) } }
  action done = all { state.status != "pending", WORKERS.forall(w => state.pc.get(w).in(Set(Idle, Finished))), state' = state }

  action step = any {
    nondet w = oneOf(WORKERS)
    any { selectPending(w), updateClaimed(w), sendTransfer(w), finish(w) },
    done }

  val AtMostOnce = state.sent.size() <= 1
}
module twoWorkers { import payouts(WORKERS = Set(1, 2)).* }
