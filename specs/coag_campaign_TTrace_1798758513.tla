---- MODULE coag_campaign_TTrace_1798758513 ----
EXTENDS Sequences, TLCExt, Toolbox, coag_campaign, Naturals, TLC

_expression ==
    LET coag_campaign_TEExpression == INSTANCE coag_campaign_TEExpression
    IN coag_campaign_TEExpression!expression
----

_trace ==
    LET coag_campaign_TETrace == INSTANCE coag_campaign_TETrace
    IN coag_campaign_TETrace!trace
----

_prop ==
    ~<>[](
        next = ((0 :> 2 @@ 1 :> 4))
        /\
        phase = ((0 :> "idle" @@ 1 :> "idle"))
        /\
        cur = ((0 :> 1 @@ 1 :> 3))
        /\
        times = ((0 :> 1 @@ 1 :> 1 @@ 2 :> 1 @@ 3 :> 1))
        /\
        failDone = ((0 :> {1} @@ 1 :> {3}))
        /\
        overlaps = ((0 :> 0 @@ 1 :> 0))
        /\
        merged = (FALSE)
        /\
        cancelled = (FALSE)
        /\
        mergedFailures = ({})
        /\
        done = ((0 :> {0, 1} @@ 1 :> {2, 3}))
    )
----

_init ==
    /\ overlaps = _TETrace[1].overlaps
    /\ cancelled = _TETrace[1].cancelled
    /\ merged = _TETrace[1].merged
    /\ done = _TETrace[1].done
    /\ next = _TETrace[1].next
    /\ mergedFailures = _TETrace[1].mergedFailures
    /\ times = _TETrace[1].times
    /\ phase = _TETrace[1].phase
    /\ cur = _TETrace[1].cur
    /\ failDone = _TETrace[1].failDone
----

_next ==
    /\ \E i,j \in DOMAIN _TETrace:
        /\ \/ /\ j = i + 1
              /\ i = TLCGet("level")
        /\ overlaps  = _TETrace[i].overlaps
        /\ overlaps' = _TETrace[j].overlaps
        /\ cancelled  = _TETrace[i].cancelled
        /\ cancelled' = _TETrace[j].cancelled
        /\ merged  = _TETrace[i].merged
        /\ merged' = _TETrace[j].merged
        /\ done  = _TETrace[i].done
        /\ done' = _TETrace[j].done
        /\ next  = _TETrace[i].next
        /\ next' = _TETrace[j].next
        /\ mergedFailures  = _TETrace[i].mergedFailures
        /\ mergedFailures' = _TETrace[j].mergedFailures
        /\ times  = _TETrace[i].times
        /\ times' = _TETrace[j].times
        /\ phase  = _TETrace[i].phase
        /\ phase' = _TETrace[j].phase
        /\ cur  = _TETrace[i].cur
        /\ cur' = _TETrace[j].cur
        /\ failDone  = _TETrace[i].failDone
        /\ failDone' = _TETrace[j].failDone

\* Uncomment the ASSUME below to write the states of the error trace
\* to the given file in Json format. Note that you can pass any tuple
\* to `JsonSerialize`. For example, a sub-sequence of _TETrace.
    \* ASSUME
    \*     LET J == INSTANCE Json
    \*         IN J!JsonSerialize("coag_campaign_TTrace_1798758513.json", _TETrace)

=============================================================================

 Note that you can extract this module `coag_campaign_TEExpression`
  to a dedicated file to reuse `expression` (the module in the 
  dedicated `coag_campaign_TEExpression.tla` file takes precedence 
  over the module `coag_campaign_TEExpression` below).

---- MODULE coag_campaign_TEExpression ----
EXTENDS Sequences, TLCExt, Toolbox, coag_campaign, Naturals, TLC

expression == 
    [
        \* To hide variables of the `coag_campaign` spec from the error trace,
        \* remove the variables below.  The trace will be written in the order
        \* of the fields of this record.
        overlaps |-> overlaps
        ,cancelled |-> cancelled
        ,merged |-> merged
        ,done |-> done
        ,next |-> next
        ,mergedFailures |-> mergedFailures
        ,times |-> times
        ,phase |-> phase
        ,cur |-> cur
        ,failDone |-> failDone
        
        \* Put additional constant-, state-, and action-level expressions here:
        \* ,_stateNumber |-> _TEPosition
        \* ,_overlapsUnchanged |-> overlaps = overlaps'
        
        \* Format the `overlaps` variable as Json value.
        \* ,_overlapsJson |->
        \*     LET J == INSTANCE Json
        \*     IN J!ToJson(overlaps)
        
        \* Lastly, you may build expressions over arbitrary sets of states by
        \* leveraging the _TETrace operator.  For example, this is how to
        \* count the number of times a spec variable changed up to the current
        \* state in the trace.
        \* ,_overlapsModCount |->
        \*     LET F[s \in DOMAIN _TETrace] ==
        \*         IF s = 1 THEN 0
        \*         ELSE IF _TETrace[s].overlaps # _TETrace[s-1].overlaps
        \*             THEN 1 + F[s-1] ELSE F[s-1]
        \*     IN F[_TEPosition - 1]
    ]

=============================================================================



Parsing and semantic processing can take forever if the trace below is long.
 In this case, it is advised to uncomment the module below to deserialize the
 trace from a generated binary file.

\*
\*---- MODULE coag_campaign_TETrace ----
\*EXTENDS IOUtils, coag_campaign, TLC
\*
\*trace == IODeserialize("coag_campaign_TTrace_1798758513.bin", TRUE)
\*
\*=============================================================================
\*

---- MODULE coag_campaign_TETrace ----
EXTENDS coag_campaign, TLC

trace == 
    <<
    ([next |-> (0 :> 0 @@ 1 :> 2),phase |-> (0 :> "idle" @@ 1 :> "idle"),cur |-> (0 :> 0 @@ 1 :> 0),times |-> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {} @@ 1 :> {})]),
    ([next |-> (0 :> 0 @@ 1 :> 2),phase |-> (0 :> "running" @@ 1 :> "idle"),cur |-> (0 :> 0 @@ 1 :> 0),times |-> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {} @@ 1 :> {})]),
    ([next |-> (0 :> 0 @@ 1 :> 2),phase |-> (0 :> "running" @@ 1 :> "running"),cur |-> (0 :> 0 @@ 1 :> 2),times |-> (0 :> 0 @@ 1 :> 0 @@ 2 :> 0 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {} @@ 1 :> {})]),
    ([next |-> (0 :> 0 @@ 1 :> 3),phase |-> (0 :> "running" @@ 1 :> "idle"),cur |-> (0 :> 0 @@ 1 :> 2),times |-> (0 :> 0 @@ 1 :> 0 @@ 2 :> 1 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {} @@ 1 :> {2})]),
    ([next |-> (0 :> 0 @@ 1 :> 3),phase |-> (0 :> "running" @@ 1 :> "running"),cur |-> (0 :> 0 @@ 1 :> 3),times |-> (0 :> 0 @@ 1 :> 0 @@ 2 :> 1 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {} @@ 1 :> {2})]),
    ([next |-> (0 :> 1 @@ 1 :> 3),phase |-> (0 :> "idle" @@ 1 :> "running"),cur |-> (0 :> 0 @@ 1 :> 3),times |-> (0 :> 1 @@ 1 :> 0 @@ 2 :> 1 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {0} @@ 1 :> {2})]),
    ([next |-> (0 :> 1 @@ 1 :> 3),phase |-> (0 :> "running" @@ 1 :> "running"),cur |-> (0 :> 1 @@ 1 :> 3),times |-> (0 :> 1 @@ 1 :> 0 @@ 2 :> 1 @@ 3 :> 0),failDone |-> (0 :> {} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {0} @@ 1 :> {2})]),
    ([next |-> (0 :> 2 @@ 1 :> 3),phase |-> (0 :> "idle" @@ 1 :> "running"),cur |-> (0 :> 1 @@ 1 :> 3),times |-> (0 :> 1 @@ 1 :> 1 @@ 2 :> 1 @@ 3 :> 0),failDone |-> (0 :> {1} @@ 1 :> {}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {0, 1} @@ 1 :> {2})]),
    ([next |-> (0 :> 2 @@ 1 :> 4),phase |-> (0 :> "idle" @@ 1 :> "idle"),cur |-> (0 :> 1 @@ 1 :> 3),times |-> (0 :> 1 @@ 1 :> 1 @@ 2 :> 1 @@ 3 :> 1),failDone |-> (0 :> {1} @@ 1 :> {3}),overlaps |-> (0 :> 0 @@ 1 :> 0),merged |-> FALSE,cancelled |-> FALSE,mergedFailures |-> {},done |-> (0 :> {0, 1} @@ 1 :> {2, 3})])
    >>
----


=============================================================================

---- CONFIG coag_campaign_TTrace_1798758513 ----
CONSTANTS
    Workers = { 0 , 1 }
    N = 4
    FailAt = { 1 , 3 }
    StopOnFailure = FALSE
    Advance = TRUE
    KeepFailing = TRUE
    CancelOnPass = FALSE
    ShareCancel = TRUE
    LoopStops = TRUE
    ExitEnabled = FALSE
    SkipLastMerge = FALSE

PROPERTY
    _prop

CHECK_DEADLOCK
    \* CHECK_DEADLOCK off because of PROPERTY or INVARIANT above.
    FALSE

INIT
    _init

NEXT
    _next

CONSTANT
    _TETrace <- _trace

ALIAS
    _expression
=============================================================================
\* Generated on Fri Jan 01 00:08:33 CET 2027