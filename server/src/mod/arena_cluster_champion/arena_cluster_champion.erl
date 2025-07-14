%%----------------------------------------------------
%% 竞技场冠军赛
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_cluster_champion).
-export([
    ready/1
    ,push_top_three/1
    ,push_base/1
    ,push_role_result/3
    ,push_role_pk_log/3
    ,push_role_guess/3
    ,push_role_pk/3
    ,push_guess_pos/3
    ,push_guess/3
    ,push_pos_pk/3
    ,push_role_champion/3
    ,guess_bet/3
    ,set_formation/2
]).
-include("common.hrl").
-include("role.hrl").
-include("formation.hrl").
-include("var.hrl").
-include("arena.hrl").
-include("arena_champion.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("cluster_dynamic_group.hrl").

%% @doc 角色准备完成
-spec ready(#role{}) -> ok | {ok, #role{}}.
ready(Role) ->
    push_top_three(Role).

%% @doc 推送前三名
-spec push_top_three(#role{}) -> ok | {ok, #role{}}.
push_top_three(RoleT = #role{is_online = ?true, platform = P}) when P =/= <<"verifyios">> ->
    TopThree = arena_cluster_champion_lib:get_ext(top_three, 0),
    {ok, Role} = arena_cluster_champion_lib:trigger(RoleT, arena_cluster_champion_32),
    case sky_ladder_mgr:check_open(Role) of
        true when TopThree > 0 ->
            case var:get_var(Role, other, ?var_other_cluster_champion_top_three) of
                TopThree -> ok;
                _ ->
                    L = arena_cluster_champion_lib:get_ext(rank_top, []),
                    L1 = [{R} || R <- L],
                    Time = 
                    case arena_cluster_champion_lib:get_ext(arena_champion_state, #{}) of
                        #{state_name := StateName, step_status_time := StepStatusTime} when StateName =/= champion_end andalso StepStatusTime > 0 ->
                            StepStatusTime;
                        _ ->
                            Timeout = date:next_diff(?arena_cluster_champion_time_score_start),
                            date:unixtime() + Timeout
                    end,
                    sys_conn:pack_send(26215, {Time, L1}),
                    NRole = var:set_var(Role, other, ?var_other_cluster_champion_top_three, TopThree),
                    {ok, NRole}
            end;
        _ -> 
            ok 
    end;
push_top_three(_Role) ->
    ?DEBUG("push_top_three====", []),
    ok.

%% @doc 获取个人基本信息
-spec push_base(#role{}) -> ok.
push_base(Role = #role{id = RoleId}) ->
    case sky_ladder_mgr:check_open(Role) of
        true ->
            NowRank = arena_cluster_champion_lib:role_rank(RoleId),
            BestRank = var:get_role_var(RoleId, other, ?var_role_var_arena_cluster_champion_best_rank, 0),
            %% BestRank = util:if_true(NowRank > 0, min(NowRank, BestRank0), BestRank0),
            #champion_bet{bet = CanBet} = arena_cluster_champion_lib:cluster_get_bet(RoleId),
            Group = case arena_cluster_champion_lib:get_role(RoleId) of
                        {ok, #arena_champion_role{group32 = Group1}} -> Group1;
                        _ -> 0
                    end,
            sys_conn:pack_send(26201, {NowRank, BestRank, CanBet, Group}),
            ok;
        _ ->
            sys_conn:pack_send(26201, {0, 0, 0, 0}),
            ok 
    end.

%% @doc 冠军赛成绩
-spec push_role_result(atom(), #champion_state{}, tuple()) -> ok.
push_role_result(_StateName, _State, {RoleId, ConnPid}) ->
    case ets:lookup(arena_cluster_champion_result, RoleId) of
        [#champion_result{rank = Rank, cnum = Cnum, win = Win}] ->
            sys_conn:pack_send(ConnPid, 26206, {Rank, Cnum, Win}),
            d_ets_lib:clear_d_ets(arena_cluster_champion_result, RoleId);
        _ -> pass 
    end,
    ok.

%% @doc 冠军赛32强/4强成绩
-spec push_role_champion(atom(), #champion_state{}, tuple()) -> ok.
push_role_champion(_StateName, _State, {champion_64, ConnPid}) ->
    Data = [{Group, arena_cluster_champion_lib:get_ext({champion_32, Group}, [])} || Group <- lists:seq(1,8)],
    sys_conn:pack_send(ConnPid, 26209, {Data}),
    ok;
push_role_champion(_StateName, _State, {champion_8, ConnPid}) ->
    Data = arena_cluster_champion_lib:get_ext(champion_4, []),
    sys_conn:pack_send(ConnPid, 26210, {Data}),
    ok.

%% @doc 获取玩家的PK日志
-spec push_role_pk_log(atom(), #champion_state{}, tuple()) -> ok.
push_role_pk_log(StateName, State = #champion_state{step = Step, round = Round, round_status = RoundStatus}, {RoleId, ConnPid}) ->
    #champion_role_log{logs = Logs} = arena_cluster_champion_lib:get_log(RoleId),
    Fun = fun(N) ->
            case get_and_update_pk({RoleId, N}, StateName, State) of 
                {ok, #champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight -> false;
                {ok, PK = #champion_pk{score = Score}} -> {true, {N, Score, PK}};
                _ -> false 
            end
    end,
    L = lists:filtermap(Fun, Logs),
    sys_conn:pack_send(ConnPid, 26208, {L}),
    ok.

%% @doc 获取个人竞猜信息
-spec push_role_guess(atom(), #champion_state{}, tuple()) -> ok.
push_role_guess(StateName, State, {RoleId, ConnPid}) ->
    L = 
    case d_ets_lib:lookup_element_ets(arena_cluster_champion_bet, RoleId, #champion_bet.logs) of
        {ok, Logs} ->
            Fun = fun(#champion_bet_log{id = Id, rid = Rid, target = Target, bet = Bet, get_bet = GetBet}) ->
                 case get_and_update_pk([Id, Rid], StateName, State) of 
                     {ok, O} -> {true, {Id, Target, Bet, GetBet, O}};
                     _ -> false 
                 end
            end,
            lists:filtermap(Fun, Logs);
        _ ->
            []
    end,
    sys_conn:pack_send(ConnPid, 26205, {L}),
    ok.

%% @doc 推送我的比赛信息
-spec push_role_pk(atom(), #champion_state{}, tuple()) -> ok.
push_role_pk(StateName, State, {RoleId, ConnPid}) ->
    case get_and_update_pk(RoleId, StateName, State) of 
        {ok, PK} ->
            sys_conn:pack_send(ConnPid, 26202, PK);
        _ -> 
            sys_conn:pack_send(ConnPid, 26202, #champion_pk{})
    end,
    ok.

%% @doc 推送竞猜位置信息
-spec push_guess_pos(atom(), tuple(), pid()) -> ok.
push_guess_pos(StateName, _State, ConnPid) ->
    Data = case get(guess_info) of 
        {Group, Pos, _Id, _RoleId} when StateName =:= score_guess orelse StateName =:= champion_guess -> {Group, Pos};
        _ -> {0, 0}
    end,
    sys_conn:pack_send(ConnPid, 26211, Data),
    ok.

%% @doc 推送指定位置PK位置
-spec push_pos_pk(atom(), tuple(), tuple()) -> ok.
push_pos_pk(StateName, State, {ConnPid, Group, Pos}) ->
    Id = 10000 + Group * 1000 + Pos,
    case get_and_update_pk([Id, get({pos,Group,Pos})], StateName, State) of 
        {ok, PK} ->
            sys_conn:pack_send(ConnPid, 26212, PK);
        _ ->
            sys_conn:pack_send(ConnPid, 26212, #champion_pk{})
    end.

%% @doc 推送本次竞猜信息
-spec push_guess(atom(), tuple(), tuple()) -> ok.
push_guess(StateName, State, {RoleId, ConnPid}) ->
    case get_and_update_pk([get(guess_id), get(guess_roleid) | arena_cluster_champion_lib:get_ext(guess_id, [])], StateName, State) of
        {ok, PK = #champion_pk{a_bet = ABet, b_bet = BBet}} -> 
            {_, BetType, BetVal} = list_util:keyfind(RoleId, 1, util:get(guess_list, []), {RoleId, 0, 0}),
            ABetRatio = arena_cluster_champion_mgr:calc_bet_ratio(ABet, BBet),
            BBetRatio = arena_cluster_champion_mgr:calc_bet_ratio(BBet, ABet),
            sys_conn:pack_send(ConnPid, 26203, {BetType, BetVal, ABetRatio, BBetRatio, PK});
        _ ->
            sys_conn:pack_send(ConnPid, 26203, {0, 0, 0, 0, #champion_pk{}})
    end,
    ok.

%% @doc 设置阵法
-spec set_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
set_formation(Role, FormationSys) ->
    case sys_env:get(arena_cluster_champion_set_formation) of
        ?true ->
            {ok, NRole} = formation:save_sys_formation(Role, FormationSys),
            case role_robot:sync_role(NRole) of 
                {ok, Robot} ->
                    arena_cluster_champion_mgr:sync_role(NRole, power),
                    arena_cluster_champion_mgr:update_combat_fighter(Robot),
                    role_robot:sync_role(NRole);
                _ -> skip 
            end,
            {ok, NRole};
        _ ->
            {false, ?T("当前状态不能更新阵法")}
    end.

%% @doc 押注
-spec guess_bet(atom(), tuple(), tuple()) -> ok.
guess_bet(StateName, _State, {RoleId, RolePid, ConnPid, BetType, BetVal}) when StateName =:= score_guess orelse StateName =:= champion_guess ->
    Bet = #champion_bet{bet = CanBet, logs = Logs} = arena_cluster_champion_lib:cluster_get_bet(RoleId),
    GuessLimit = arena_cluster_champion_data:get_const(guess_limit),
    case lists:keymember(RoleId, 1, get(guess_list)) of 
        _ when BetVal > CanBet ->
            sys_conn:pack_send(ConnPid, 26204, {0, ?T("竞猜币不足"), 0, 0, 0});
        _ when BetVal > GuessLimit ->
            sys_conn:pack_send(ConnPid, 26204, {0, ?T("竞猜币押注超出上限"), 0, 0, 0});
        false ->
            Log =
            case BetType of 
                1 ->
                    put(guess_a_bet, get(guess_a_bet) + BetVal),
                    put(guess_list, [{RoleId, 1, BetVal} | get(guess_list)]),
                    ets:update_counter(arena_cluster_champion_pk, get(guess_roleid), {#champion_pk.a_bet, BetVal}),
                    #champion_bet_log{id = get(guess_id), rid = get(guess_roleid), target = 1, bet = BetVal};
                _ ->
                    put(guess_b_bet, get(guess_b_bet) + BetVal),
                    put(guess_list, [{RoleId, 2, BetVal} | get(guess_list)]),
                    ets:update_counter(arena_cluster_champion_pk, get(guess_roleid), {#champion_pk.b_bet, BetVal}),
                    #champion_bet_log{id = get(guess_id), rid = get(guess_roleid), target = 2, bet = BetVal}
            end,
            NewBet = Bet#champion_bet{bet = CanBet - BetVal, logs = [Log | Logs]},
            d_ets_lib:save_ets(arena_cluster_champion_bet, NewBet),
            sys_conn:pack_send(ConnPid, 26204, {1, ?T("押注成功"), CanBet - BetVal, BetType, BetVal}),
            ABetRatio = arena_cluster_champion_mgr:calc_bet_ratio(get(guess_a_bet), get(guess_b_bet)),
            BBetRatio = arena_cluster_champion_mgr:calc_bet_ratio(get(guess_b_bet), get(guess_a_bet)),
            role:apply(async, RolePid,{fun(R) ->
                 log:save(join, {R, ?LS("功能玩法"), ?LS("跨服冠军赛押注")}),
                 NewR = role_trigger:fire([#evt_arena_cluster_champion_bet{}], R),
                {ok, NewR}
            end}),
            catch cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, role_group, pack_send, [world, 26207, {get(guess_a_bet), get(guess_b_bet), ABetRatio, BBetRatio}]),
            role_group:pack_send(world, 26207, {get(guess_a_bet), get(guess_b_bet), ABetRatio, BBetRatio});
        _ ->
            sys_conn:pack_send(ConnPid, 26204, {0, ?T("已经竞猜过啦"), 0, 0, 0})
    end;
guess_bet(_StateName, _State, Info) ->
    sys_conn:pack_send(element(3, Info), 26204, {0, ?T("当前阶段不能押注"), 0, 0, 0}),
    ok.

%% @doc 获取并更新PK信息
-spec get_and_update_pk(any(), atom(), #champion_state{}) -> false | {ok, #champion_pk{}}.
get_and_update_pk(Id, _StateName, #champion_state{step = Step, round = Round, round_status = RoundStatus}) ->
    case arena_cluster_champion_lib:get_pk(Id) of
        {ok, O = #champion_pk{ret = 0}} when RoundStatus =:= ?arena_champion_round_status_ready -> %% 未打时，阵法会发生变化，做更新处理
            {ok, arena_cluster_champion_mgr:do_update_pk_info(O)};
        {ok, O = #champion_pk{step = Step, round = Round}} when RoundStatus =:= ?arena_champion_round_status_fight ->
            {ok, O#champion_pk{ret = 0}};
        Ret -> Ret 
    end.
            
