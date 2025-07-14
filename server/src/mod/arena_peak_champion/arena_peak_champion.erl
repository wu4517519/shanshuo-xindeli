%%----------------------------------------------------
%% 巅峰冠军赛
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion).
-export([
    push_base/1
    ,push_role_pk/3
    ,push_guess/3
    ,push_guess_update/3
    ,push_role_result/3
    ,push_role_guess/3
    ,push_role_pk_log/3
    ,push_role_champion/3
    ,push_pos_pk/3
    ,push_point/3

    ,guess_bet/3

    ,set_formation_sys/2
    ,get_formation_sys/1
    ,get_formation_ids/1

    ,get_point_info/1
    ,do_point/2
    ,reset_point/1
    ,reset_point2/1

    ,check_open/1

    ,get_main_id/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("arena_champion.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("arena_cluster.hrl").
-include("arena_peak_champion.hrl").

%% @doc 获取个人基本信息
-spec get_main_id(#role{}) -> ok.
get_main_id(#role{id = {_, Sid}}) ->
    case ets:lookup(arena_peak_champion_zone_info, Sid) of
        [{Sid, ZoneId} | _] ->
            get_main_id(ZoneId);
        _ ->
            sys_lib:srv_id()
    end;
get_main_id(ZoneId) ->
    case ets:lookup(arena_peak_champion_main_id, ZoneId) of
        [{ZoneId, Val}|_] -> Val;
        _ ->
            sys_lib:srv_id()
    end.

%% @doc 获取个人基本信息
-spec get_point_info(#role{}) -> ok.
get_point_info(Role = #role{id = RoleId, m_arena_peak_champion = #m_arena_peak_champion{old_periods = L}}) ->
    case arena_peak_champion:check_open(Role) of
        false -> sys_conn:pack_send(27730, {[{Type, ?true} || {Type, _} <- L]});
        _ ->
            case lists:keyfind(1, 1, L) of
                {_, ?true} -> sys_conn:pack_send(27730, {L});
                _ ->
                    Sid = arena_peak_champion:get_main_id(Role),
                    case cluster_lib:cast(Sid, arena_peak_champion_mgr, apply, [{arena_peak_champion, push_point, [{RoleId, get('@conn_pid'), L}]}]) of
                        {error, _} ->
                            sys_conn:pack_send(27730, {[{Type, ?true} || {Type, _} <- L]}),
                            ok;
                        _ -> ok
                    end
            end
    end.

%% @doc 获取个人基本信息
-spec do_point(#role{}, pos_integer()) -> ok.
do_point(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{old_periods = L}}, Type) when Type == 1 orelse Type == 2 ->
    NewM = M#m_arena_peak_champion{old_periods = lists:keystore(Type, 1, L, {Type, ?true})},
    NewRole = Role#role{m_arena_peak_champion = NewM},
    {ok, NewRole};
do_point(Role, _Type) ->
    {ok, Role}.

%% @doc 获取个人基本信息
-spec reset_point(#role{}) -> ok.
reset_point(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{zone_id = Time}}) ->
    Now = date:unixtime(),
    case Now >= Time of
        true ->
            NewM = M#m_arena_peak_champion{zone_id = Now + date:next_diff({5,59,59}), old_periods = [{1, 0}, {2, 0}]},
            NewRole = Role#role{m_arena_peak_champion = NewM},
            {ok, NewRole};
        _ ->
            {ok, Role}
    end.
reset_point2(Role = #role{m_arena_peak_champion = M}) ->
    NewM = M#m_arena_peak_champion{old_periods = [{1, 0}, {2, 0}]},
    Role#role{m_arena_peak_champion = NewM}.

%% @doc 获取个人基本信息
-spec push_base(#role{}) -> ok.
push_base(Role = #role{id = RoleId}) ->
    MainId = arena_peak_champion:get_main_id(Role),
    {NowRank, _Score, _Power, Group256, Group64} = arena_peak_champion_db:cluster_role_rank_info(MainId, RoleId),
    BestRank = var:get_role_var(RoleId, other, ?var_role_var_arena_peak_champion_best_rank, 0),
    #champion_bet{bet = CanBet} = arena_peak_champion_db:cluster_get_bet(MainId, RoleId),
    sys_conn:pack_send(27701, {NowRank, BestRank, CanBet, Group256, Group64}),
    ok.


%% @doc 推送我的比赛信息
-spec push_role_pk(atom(), #champion_state{}, tuple()) -> ok.
push_role_pk(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    case arena_peak_champion_db:get_pk(RoleId) of
        {ok, PKT = #peak_champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight ->
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27702, PK#peak_champion_pk{ret = 0});
        {ok, PKT} ->
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27702, PK);
        _ ->
            sys_conn:pack_send(ConnPid, 27702, #peak_champion_pk{})
    end,
    ok.

%% @doc 推送我的红点信息
-spec push_point(atom(), #champion_state{}, tuple()) -> ok.
push_point(idle, State = #champion_state{}, {_RoleId, ConnPid, L}) ->
    sys_conn:pack_send(ConnPid, 27730, {[{Type, ?true} || {Type, _} <- L]}),
    ok;
push_point(StateName, State = #champion_state{step = Step, round = Round}, {RoleId, ConnPid, L}) ->
    case arena_peak_champion_db:get_pk(RoleId) of
        {ok, #peak_champion_pk{step = Step, round = Round}} ->
            sys_conn:pack_send(ConnPid, 27730, {lists:keystore(1, 1, L, {1, 0})});
        _ ->
            sys_conn:pack_send(ConnPid, 27730, {lists:keystore(1, 1, L, {1, 1})})
    end,
    ok.

%% @doc 推送本次竞猜信息
-spec push_guess(atom(), tuple(), tuple()) -> ok.
push_guess(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    case arena_peak_champion_db:get_pk([get(guess_id), get(guess_roleid) | arena_peak_champion_db:get_ext(guess_id, [])]) of
        {ok, PKT = #peak_champion_pk{step = Step, round = Round, a_bet = ABet, b_bet = BBet}} when RoundStatus =:= ?arena_champion_round_status_fight ->
            {_, BetType, BetVal} = list_util:keyfind(RoleId, 1, util:get(guess_list, []), {RoleId, 0, 0}),
            ABetRatio = arena_peak_champion_mgr:calc_bet_ratio(ABet, BBet),
            BBetRatio = arena_peak_champion_mgr:calc_bet_ratio(BBet, ABet),
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27703, {BetType, BetVal, ABetRatio, BBetRatio, PK#peak_champion_pk{ret = 0}});
        {ok, PKT = #peak_champion_pk{a_bet = ABet, b_bet = BBet}} ->
            {_, BetType, BetVal} = list_util:keyfind(RoleId, 1, util:get(guess_list, []), {RoleId, 0, 0}),
            ABetRatio = arena_peak_champion_mgr:calc_bet_ratio(ABet, BBet),
            BBetRatio = arena_peak_champion_mgr:calc_bet_ratio(BBet, ABet),
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27703, {BetType, BetVal, ABetRatio, BBetRatio, PK});
        _ ->
            sys_conn:pack_send(ConnPid, 27703, {0, 0, 0, 0, #peak_champion_pk{}})
    end,
    ok.

%% @doc 推送本次竞猜信息
-spec push_guess_update(atom(), tuple(), tuple()) -> ok.
push_guess_update(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    case arena_peak_champion_db:get_pk([get(guess_id), get(guess_roleid) | arena_peak_champion_db:get_ext(guess_id, [])]) of
        {ok, #peak_champion_pk{step = Step, round = Round, a_bet = ABet, b_bet = BBet}} ->
%%            {_, BetType, BetVal} = list_util:keyfind(RoleId, 1, util:get(guess_list, []), {RoleId, 0, 0}),
            ABetRatio = arena_peak_champion_mgr:calc_bet_ratio(ABet, BBet),
            BBetRatio = arena_peak_champion_mgr:calc_bet_ratio(BBet, ABet),
            sys_conn:pack_send(ConnPid, 27707, {ABet, BBet, ABetRatio, BBetRatio});
        _ ->
            sys_conn:pack_send(ConnPid, 27707, {0, 0, 0, 0})
    end,
    ok.

%% @doc 获取个人竞猜信息
-spec push_role_guess(atom(), #champion_state{}, tuple()) -> ok.
push_role_guess(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    L =
        case d_ets_lib:lookup_element_ets(arena_peak_champion_bet, RoleId, #champion_bet.logs) of
            {ok, Logs} ->
                Fun = fun(#champion_bet_log{id = Id, rid = Rid, target = Target, bet = Bet, get_bet = GetBet}) ->
                    case arena_peak_champion_db:get_pk([Id, Rid]) of
                        {ok, OT = #peak_champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight ->
                            O = to_cli_pk(OT),
                            {true, {Id, Target, Bet, GetBet, O#peak_champion_pk{ret = 0}}};
                        {ok, OT = #peak_champion_pk{}} ->
                            O = to_cli_pk(OT),
                            {true, {Id, Target, Bet, GetBet, O}};
                        _ -> false
                    end
                end,
                lists:filtermap(Fun, Logs);
            _ ->
                []
        end,
    sys_conn:pack_send(ConnPid, 27705, {L}),
    ok.

%% @doc 获取玩家的PK日志
-spec push_role_pk_log(atom(), #champion_state{}, tuple()) -> ok.
push_role_pk_log(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    #champion_role_log{logs = Logs} = arena_peak_champion_db:get_log(RoleId),
    Fun = fun(N) ->
        case arena_peak_champion_db:get_pk({RoleId, N}) of
            {ok, #peak_champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight -> false;
            {ok, PKT = #peak_champion_pk{score = Score}} ->
                PK = to_cli_pk(PKT),
                {true, {N, Score, PK}};
            _ -> false
        end
          end,
    L = lists:filtermap(Fun, Logs),
    sys_conn:pack_send(ConnPid, 27708, {L}),
    ok.

%% @doc 冠军赛成绩
-spec push_role_result(atom(), #champion_state{}, tuple()) -> ok.
push_role_result(_StateName, _State, {RoleId, ConnPid}) ->
    case ets:lookup(arena_peak_champion_result, RoleId) of
        [#champion_result{rank = Rank, cnum = Cnum, win = Win}] ->
            sys_conn:pack_send(ConnPid, 27706, {Rank, Cnum, Win}),
            d_ets_lib:clear_d_ets(arena_peak_champion_result, RoleId);
        _ -> pass
    end,
    ok.

%% @doc 冠军赛32强/4强成绩
-spec push_role_champion(atom(), #champion_state{}, tuple()) -> ok.
push_role_champion(_StateName, _State, {champion_256, ZoneId, ConnPid}) ->
    Data = [{Group, arena_peak_champion_db:get_ext({champion_256, Group}, [])} || Group <- lists:seq(1,16)],
    sys_conn:pack_send(ConnPid, 27709, {ZoneId, 1, Data}),
    ok;
push_role_champion(_StateName, _State, {champion_64, ZoneId, ConnPid}) ->
    Data = [{Group, arena_peak_champion_db:get_ext({champion_64, Group}, [])} || Group <- lists:seq(1,8)],
    sys_conn:pack_send(ConnPid, 27709, {ZoneId, 2, Data}),
    ok;
push_role_champion(_StateName, _State, {champion_4, ZoneId, ConnPid}) ->
    Data = arena_peak_champion_db:get_ext(champion_4, []),
    sys_conn:pack_send(ConnPid, 27710, {ZoneId, Data}),
    ok.

%% @doc 推送指定位置PK位置
-spec push_pos_pk(atom(), tuple(), tuple()) -> ok.
push_pos_pk(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {ZoneId, Type, Group, Pos, ConnPid}) ->
    Id = case Type of
             3 -> 10000 + Group * 1000 + Pos;
             2 -> 100000 + Group * 1000 + Pos;
             1 -> 1000000 + Group * 1000 + Pos
         end,
    case arena_peak_champion_db:get_pk([Id, get({pos,Group,Pos})]) of
        {ok, PKT = #peak_champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight ->
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27712, {ZoneId, Type, PK#peak_champion_pk{ret = 0}});
        {ok, PKT} ->
            PK = to_cli_pk(PKT),
            sys_conn:pack_send(ConnPid, 27712, {ZoneId, Type, PK});
        _ ->
            sys_conn:pack_send(ConnPid, 27712, {ZoneId, Type, #peak_champion_pk{}})
    end.

%% 主要是将#arena_peak_role_partner.ext转为list
to_cli_pk(PKT = #peak_champion_pk{a_defense = ADefense, b_defense = BDefense}) ->
    NewADefense = [to_cli_defense(AD) || AD <- ADefense],
    NewBDefense = [to_cli_defense(BD) || BD <- BDefense],
    PKT#peak_champion_pk{a_defense = NewADefense, b_defense = NewBDefense}.
to_cli_defense(BDefense = #arena_peak_role_defense{plist = PL}) ->
    NewPL = [to_cli_partner(P) || P <- PL],
    BDefense#arena_peak_role_defense{plist = NewPL}.
to_cli_partner(P = #arena_peak_role_partner{ext = Ext}) ->
    NewExt = maps:to_list(Ext),
    P#arena_peak_role_partner{ext = NewExt}.

%% @doc 押注
-spec guess_bet(atom(), tuple(), tuple()) -> ok.
guess_bet(StateName, _State, {RoleId, RolePid, ConnPid, BetType, BetVal}) when StateName =:= score_guess orelse StateName =:= champion_guess ->
    Bet = #champion_bet{bet = CanBet, logs = Logs} = arena_peak_champion_db:get_bet(RoleId),
    GuessLimit = arena_peak_champion_data:get_constant(guess_limit),
    case lists:keymember(RoleId, 1, get(guess_list)) of
        _ when BetVal > CanBet ->
            sys_conn:pack_send(ConnPid, 27704, {0, ?T("竞猜币不足"), 0, 0, 0});
        _ when BetVal > GuessLimit ->
            sys_conn:pack_send(ConnPid, 27704, {0, ?T("竞猜币押注超出上限"), 0, 0, 0});
        false ->
            Log =
                case BetType of
                    1 ->
                        NewVal = get(guess_a_bet) + BetVal,
                        put(guess_a_bet, NewVal),
                        d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_a_bet, NewVal}),
                        NewGuessList = [{RoleId, 1, BetVal} | get(guess_list)],
                        put(guess_list, NewGuessList),
                        d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_list, NewGuessList}),
                        ets:update_counter(arena_peak_champion_pk, get(guess_roleid), {#peak_champion_pk.a_bet, BetVal}),
%%                        dets:update_counter(arena_peak_champion_pk, get(guess_roleid), {#peak_champion_pk.a_bet, BetVal}),
                        #champion_bet_log{id = get(guess_id), rid = get(guess_roleid), target = 1, bet = BetVal};
                    _ ->
                        NewVal = get(guess_b_bet) + BetVal,
                        put(guess_b_bet, NewVal),
                        d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_b_bet, NewVal}),
                        NewGuessList = [{RoleId, 2, BetVal} | get(guess_list)],
                        put(guess_list, NewGuessList),
                        d_ets_lib:save_d_ets(arena_peak_champion_ext, {guess_list, NewGuessList}),

                        ets:update_counter(arena_peak_champion_pk, get(guess_roleid), {#peak_champion_pk.b_bet, BetVal}),
%%                        dets:update_counter(arena_peak_champion_pk, get(guess_roleid), {#peak_champion_pk.b_bet, BetVal}),
                        #champion_bet_log{id = get(guess_id), rid = get(guess_roleid), target = 2, bet = BetVal}
                end,
            NewBet = Bet#champion_bet{bet = CanBet - BetVal, logs = [Log | Logs]},
            d_ets_lib:save_d_ets(arena_peak_champion_bet, NewBet),
            sys_conn:pack_send(ConnPid, 27704, {1, ?T("押注成功"), CanBet - BetVal, BetType, BetVal}),
            ABetRatio = arena_peak_champion_mgr:calc_bet_ratio(get(guess_a_bet), get(guess_b_bet)),
            BBetRatio = arena_peak_champion_mgr:calc_bet_ratio(get(guess_b_bet), get(guess_a_bet)),
            role:apply(async, RolePid,{fun(R) ->
                log:save(join, {R, ?LS("功能玩法"), ?LS("巅峰冠军赛押注")}),
%%                 NewR = role_trigger:fire([#evt_championships_bet{}], R),
                {ok, R}
            end}),
            arena_peak_champion_mgr:cluster_cast(arena_peak_champion_mgr, info, [{do_notify_state_guess}]);
%%            arena_peak_champion_mgr:cluster_cast(arena_peak_champion_mgr, info, [{do_notify_state_guess, {get(guess_a_bet), get(guess_b_bet), ABetRatio, BBetRatio}}]);
%%            role_group:pack_send(world, 27707, {get(guess_a_bet), get(guess_b_bet), ABetRatio, BBetRatio});
        _ ->
            sys_conn:pack_send(ConnPid, 27704, {0, ?T("已经竞猜过啦"), 0, 0, 0})
    end;
guess_bet(_StateName, _State, Info) ->
    sys_conn:pack_send(element(3, Info), 27704, {0, ?T("当前阶段不能押注"), 0, 0, 0}),
    ok.

%% @doc 判断是否达到开启条件
-spec check_open(#role{}) -> atom().
check_open(#role{lev = Lev}) ->
    (Lev >= arena_peak_champion_data:get_constant(open_lev_limit)) andalso (world_lev:get_world_lev() >= arena_peak_champion_data:get_constant(open_world_lev_limit)).

%% @doc 获取所有在精英段位赛的伙伴id
-spec get_formation_ids(#role{}) -> pos_integer().
get_formation_ids(Role = #role{m_arena_peak_champion = #m_arena_peak_champion{defense = Defense}}) ->
    case check_open(Role) of
        false -> [];
        _ ->
            PosInfos = lists:flatten([PosInfo || {_, _, PosInfo, _} <- Defense]),
            [PId || #formation_pos{id = PId} <- PosInfos]
    end.

%% @doc 设置阵法类型
-spec set_formation_sys(#role{}, list()) -> {ok, #role{}} | {false, binary()}.
set_formation_sys(Role = #role{m_arena_peak_champion = M}, Formations) ->
    case check_can_set(Role, Formations) of
        {false, Msg} ->
            {false, Msg};
        {ok, FormationsT} ->
            NewRole = Role#role{m_arena_peak_champion = M#m_arena_peak_champion{defense = FormationsT}},
            role_robot:sync_role(NewRole),
            {ok, NewRole}
    end.

check_can_set(_, []) -> {false, ?T("至少需要布置一个英雄")};
check_can_set(_Role, Formations) when length(Formations) > 3 -> {false, ?T("最多布置3个队伍")};
check_can_set(_Role, Formations) when length(Formations) < 2 -> {false, ?T("至少布置2个队伍")};
check_can_set(Role, Formations) ->
    case check_formations(Role, Formations, []) of
        {false, Msg} ->
            {false, Msg};
        {ok, NFormations} ->
            {ok, NFormations}
    end.
check_formations(#role{}, [], L) ->
    NewL = [{Order, FormationType, NewPosInfo, HallowsId} || {Order, FormationType, NewPosInfo, HallowsId} <- L, NewPosInfo =/= []],
    Len = length(NewL),
    case Len < 2 of
        true -> {false, ?T("至少上阵两队英雄")};
        _ ->
            {ok, NewL}
    end;
check_formations(Role = #role{partner_bag = #partner_bag{partner_list = PL}}, [{Order, FormationType, PosInfo, HallowsId}|Formations], L) ->
    case lists:keymember(HallowsId, 4, L)  of
        true when HallowsId =/= 0 -> {false, ?T("不同队伍不能共用同一神器")};
        _ ->
            case lists:keymember(Order, 1, L) of
                true ->
                    {false, ?T("重复布阵同一队伍")};
                _ ->
                    AllPos = lists:flatten([NPosInfo || {_, _, NPosInfo, _} <- L]),
                    AllIds = [IdT || #formation_pos{id = IdT} <- AllPos],
                    PosIds = [IdT || {_, IdT} <- PosInfo],
                    AllBids = get_partner_bid(AllIds, PL, []),
                    PosBids = get_partner_bid(PosIds, PL, []),
                    case check_pos_info(PosInfo, AllPos) of
                        {false, Msg} -> {false, Msg};
                        _ ->
                            case check_partner_bid_num(PosBids, AllBids) of
                                {false, Msg} -> {false, Msg};
                                _ ->
                                    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
                                        {false, Reason} ->
                                            {false, Reason};
                                        {ok, NewPosInfo} ->
                                            check_formations(Role, Formations, [{Order, FormationType, NewPosInfo, HallowsId}|L])
                                    end
                            end
                    end
            end
    end.
check_pos_info([], _AllPos) -> ok;
check_pos_info([{_Pos, Id} | PosInfo], AllPos) ->
    case lists:keymember(Id, #formation_pos.id, AllPos) of
        true -> {false, ?T("同一伙伴不能在多个队伍上阵")};
        _ ->
            check_pos_info(PosInfo, AllPos)
    end.

check_partner_bid_num([], _AllBids) -> ok;
check_partner_bid_num([Bid | Other], AllBids) ->
    Len = length([1 || BidT <- AllBids, BidT == Bid]),
    case Len >= 2 of
        true ->
            {false, ?T("同一类型的伙伴最多上阵两个")};
        _ ->
            check_partner_bid_num(Other, AllBids)
    end.

get_partner_bid([], _PL, AllBid) ->
    AllBid;
get_partner_bid([Id | Other], PL, AllBid) ->
    case partner_lib:get_partner(PL, Id) of
        #partner{bid = Bid} ->
            get_partner_bid(Other, PL, [Bid | AllBid]);
        _ ->
            get_partner_bid(Other, PL, AllBid)
    end.

%% @doc 获取阵容
get_formation_sys(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{defense = []}}) ->
    {_, _, Defense} = arena_cluster:get_formation_sys(Role, ?arena_cluster_formation_type_def),
    NDefense = [{OrderId, FormationType, PosInfo, HallowsId} || {OrderId, FormationType, PosInfo, HallowsId, _} <- Defense],
    NewM = M#m_arena_peak_champion{defense = NDefense},
    NewRole = Role#role{m_arena_peak_champion = NewM},
    {ok, NewRole, NDefense};
get_formation_sys(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{defense = Defense}}) ->
    PushFormations = [{OrderT, FormationTypeT, [FP || FP = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Defense],
    case PushFormations of
        [_ | _] ->
            {ok, Role, PushFormations};
        _ ->
            get_formation_sys(Role#role{m_arena_peak_champion = M#m_arena_peak_champion{defense = []}})
    end.