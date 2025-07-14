%%----------------------------------------------------
%% 精英赛匹配进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_match_mgr).
-behaviour(gen_server).
-export([info/1, cast/2, call/1, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    do_open_match_pro/0
    ,tab/1
    ,do_match/1
]).
-record(state, {}).
-include("common.hrl").
-include("arena_elite.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

-define(match_pro_num, 20).

do_open_match_pro() ->
    do_open_match_pro(?match_pro_num).

%% 启动精英赛匹配进程
do_open_match_pro(0) -> ok;
do_open_match_pro(N) ->
    arena_elite_match_mgr:start_link(N),
    do_open_match_pro(N - 1).

%% 匹配进程名
tab(1) -> arena_elite_match_1;
tab(2) -> arena_elite_match_2;
tab(3) -> arena_elite_match_3;
tab(4) -> arena_elite_match_4;
tab(5) -> arena_elite_match_5;
tab(6) -> arena_elite_match_6;
tab(7) -> arena_elite_match_7;
tab(8) -> arena_elite_match_8;
tab(9) -> arena_elite_match_9;
tab(10) -> arena_elite_match_10;
tab(11) -> arena_elite_match_11;
tab(12) -> arena_elite_match_12;
tab(13) -> arena_elite_match_13;
tab(14) -> arena_elite_match_14;
tab(15) -> arena_elite_match_15;
tab(16) -> arena_elite_match_16;
tab(17) -> arena_elite_match_17;
tab(18) -> arena_elite_match_18;
tab(19) -> arena_elite_match_19;
tab(20) -> arena_elite_match_20;
tab(N) when N > ?match_pro_num -> tab(N rem ?match_pro_num + 1).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Rid, Info) ->
    LoaclName = tab(Rid),
    ?DEBUG("===进程~w=====信息:~w", [LoaclName, Info]),
    gen_server:cast(LoaclName, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(Num) ->
    LocalName = list_to_atom(lists:concat(["arena_elite_match_", Num])),
    gen_server:start_link({local, LocalName}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast({arena_elite, RolePid, LimitPower, MLev, LimitScore, RoleId, IsKing, Round, LastId}, State) ->
    try
        ScoreRios = arena_elite_data:get_macth_limit_score(MLev),
        MaxRound = length(ScoreRios),
        {_, MinScoreRio, MaxScoreRio} = list_util:keyfind(Round, 1, ScoreRios, {Round, -1000, 100000}),
        LimitMinScore = trunc((1000 + MinScoreRio) * LimitPower * 0.001),
        LimitMaxScore = trunc((1000 + MaxScoreRio) * max(LimitPower, 1) * 0.001),
        LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
        RoleZid = arena_elite_mgr:get_zid(RoleId),
        ?DEBUG("RoleId=~w=对手战力== Round=~w power = ~w score=~w min_score=~w max_score=~w IsKing=~w", [RoleId, Round, LimitPower, LimitScore, LimitMinScore, LimitMaxScore, IsKing]),
        Fun = ets:fun2ms(fun(#c_e_role{id = IdT, lev = Lev, power = PowerT, look_id = AvatarIdT, score = ScoreT, match_power = MatchPowerT, elite_lev = LevT, zid = Zid})
            when MatchPowerT =< LimitMaxScore
            andalso MatchPowerT >= LimitMinScore
            andalso IdT =/= RoleId
            andalso IdT =/= LastId
            andalso Lev >= LimitLev
            andalso RoleZid == Zid   %% 合服后可能出现赛区不同
            -> {IdT, PowerT, ScoreT, LevT, AvatarIdT} end),
        case ets:select(arena_elite_role, Fun, 20) of
            {SelList = [_ | _], _} ->
    %%            {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId} = list_util:rand(SelList),
                {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId} = do_match2(MLev, LimitScore, SelList, 1),
                role:apply(async, RolePid, {arena_elite_lib, match_over, [{TarRoleId, TarPower, TarScore, TarLev, TarAvatarId}]}),
                ok;
            _ when Round > MaxRound ->
                role:apply(async, RolePid, {arena_elite_lib, match_over, [false2]}),
                ok;
            _ ->
                gen_server:cast(self(), {arena_elite, RolePid, LimitPower, MLev, LimitScore, RoleId, IsKing, Round + 1, LastId})
        end
    catch
        Type:Err ->
            ?ERR("=====match error=type:~w====Err:~w===stacktrace:~w==", [Type, Err, erlang:get_stacktrace()]),
            ?ERR("=====match error==~w==", [{LimitPower, MLev, LimitScore, RoleId, IsKing, Round}]),
            role:apply(async, RolePid, {arena_elite_lib, match_over, [false2]})
    end,
    {noreply, State};
handle_cast({RolePid, LimitPower, MLev, LimitScore, RoleId, IsKing, Round, LastId}, State) ->
    erlang:send_after(util:rand(3000, 5000), self(), {RolePid, LimitPower, MLev, LimitScore, RoleId, IsKing, Round, LastId}),
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({RolePid, LimitPower, MLev, LimitScore, RoleId, IsKing, Round, LastId}, State) ->
    try
        RoleZid = arena_elite_mgr:get_zid(RoleId),
        case big_world_lib:is_link() of
            true ->
                case big_world_lib:call(center, ?MODULE, do_match, [{RoleId, LimitPower, MLev, LimitScore, [], IsKing, Round, LastId, RoleZid}]) of
                    {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId} ->
                        role:apply(async, RolePid, {arena_elite_lib, match_over, [{TarRoleId, TarPower, TarScore, TarLev, TarAvatarId}]}),
                        ok;
                    _ ->
                        role:apply(async, RolePid, {arena_elite_lib, match_over, [false]}),
                        ok
                end;
            _ ->
                case cluster_lib:is_link() of
                    true ->
                        case cluster_lib:call(center, ?MODULE, do_match, [{RoleId, LimitPower, MLev, LimitScore, [], IsKing, Round, LastId, RoleZid}]) of
                            {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId} ->
                                role:apply(async, RolePid, {arena_elite_lib, match_over, [{TarRoleId, TarPower, TarScore, TarLev, TarAvatarId}]}),
                                ok;
                            _ ->
                                role:apply(async, RolePid, {arena_elite_lib, match_over, [false]}),
                                ok
                        end;
                    _ ->
                        case do_local_match({RoleId, LimitPower, MLev, LimitScore, IsKing, Round, LastId, [], RoleZid}) of
                            {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId} ->
                                role:apply(async, RolePid, {arena_elite_lib, match_over, [{TarRoleId, TarPower, TarScore, TarLev, TarAvatarId}]}),
                                ok;
                            _ ->
                                role:apply(async, RolePid, {arena_elite_lib, match_over, [false]}),
                                ok
                        end
                end
        end
    catch
        Type:Err ->
            ?ERR("=====match error=type:~w====Err:~w===stacktrace:~w==", [Type, Err, erlang:get_stacktrace()]),
            ?ERR("=====匹配参数==~w==", [{LimitPower, MLev, LimitScore, RoleId, IsKing, Round, LastId}]),
            role:apply(async, RolePid, {arena_elite_lib, match_over, [false]})
    end,
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%do_local_match({_, _MatchPower, MLev, LimitScore, _IsKing, Round, _LastId, MatchList, _RoleZid}) when Round>6 ->
%%    do_match2(MLev, LimitScore, MatchList, 1);
do_local_match({RoleId, MatchPower, MLev, LimitScore, IsKing, Round, LastId, MatchList, RoleZid}) ->
    ScoreRios = arena_elite_data:get_macth_limit_score(MLev),
    case Round > length(ScoreRios) of
        true ->
            do_match2(MLev, LimitScore, MatchList, 1);
        _ ->
            {_, MinScoreRio, MaxScoreRio} = list_util:keyfind(Round, 1, ScoreRios, {Round, -1000, 100000}),
            LimitMinScore = trunc((1000 + MinScoreRio) * MatchPower * 0.001),
            LimitMaxScore = trunc((1000 + MaxScoreRio) * max(MatchPower, 1) * 0.001),
            ?DEBUG("RoleId=~w=对手战力== Round=~w power = ~w score=~w min_score=~w max_score=~w IsKing=~w, zid=~w", [RoleId, Round, MatchPower, LimitScore, LimitMinScore, LimitMaxScore, IsKing, RoleZid]),

            LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
            Fun = ets:fun2ms(fun(#c_e_role{id = IdT, zid = Zid, lev = Lev, power = PowerT, look_id = AvatarIdT, score = ScoreT, match_power = MatchPowerT, elite_lev = LevT, is_king = TarIsKing})
                when  MatchPowerT =< LimitMaxScore
                andalso MatchPowerT >= LimitMinScore
                andalso TarIsKing == IsKing
                andalso IdT =/= RoleId
                andalso IdT =/= LastId
                andalso Lev >= LimitLev
        andalso RoleZid == Zid
                -> {IdT, PowerT, ScoreT, LevT, AvatarIdT} end),
            case ets:select(arena_elite_role, Fun, 20) of
                {MatchL = [_ | _], _} ->
                    NewMatchList = MatchList ++ MatchL,
                    case length(NewMatchList) >= 20 of
                        true ->
                            do_match2(MLev, LimitScore, NewMatchList, 1);
                        _ ->
                            do_local_match({RoleId, MatchPower, MLev, LimitScore, IsKing, Round + 1, LastId, NewMatchList, RoleZid})
                    end;
                _ ->
                    do_local_match({RoleId, MatchPower, MLev, LimitScore, IsKing, Round + 1, LastId, MatchList, RoleZid})
            end
    end.

%%do_match({_RoleId, _MatchPower, MLev, LimitScore, MatchList, _IsKing, Round, _LastId, _RoleZid}) when Round > 6 ->
%%    do_match2(MLev, LimitScore, MatchList, 2);
do_match({RoleId, MatchPower, MLev, LimitScore, MatchList, IsKing, Round, LastId, RoleZid}) ->
    PowerRios = arena_elite_data:get_macth_limit_match_power(MLev),
    case Round > length(PowerRios) of
        true ->
            do_match2(MLev, LimitScore, MatchList, 2);
        _ ->
            case Round > 5 of
                true ->
                    ?INFO("玩家~w匹配5轮未匹配到对手，MatchPower = ~w，MLev = ~w, score=~w, IsKing=~w, RoleZid =~w, 匹配对手长度~w", [RoleId, MatchPower, MLev, LimitScore, IsKing, RoleZid, length(MatchList)]);
                _ ->
                    ok
            end,

            LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
            {_, MinPowerRio, MaxPowerRio} = list_util:keyfind(Round, 1, PowerRios, {Round, -1000, 100000}),
            LimitMinMatchPower = trunc((1000 + MinPowerRio) * MatchPower * 0.001),
            LimitMaxMatchPower = trunc((1000 + MaxPowerRio) * 0.001 * max(MatchPower, 1)),
            ?DEBUG("RoleId=~w=对手战力== Round=~w MatchPower = ~w score=~w LimitMinMatchPower=~w LimitMaxMatchPower=~w IsKing=~w", [RoleId, Round, MatchPower, LimitScore, LimitMinMatchPower, LimitMaxMatchPower, IsKing]),

            TabLists = [c_arena_elite_mgr:tab(TabId) || TabId <- util:shuffle(lists:seq(1, 20))],

            DoFun = ets:fun2ms(fun(#c_e_role{id = IdT, zid = Zid, lev = Lev, power = PowerT, look_id = AvatarIdT, match_power = MatchPowerT, score = ScoreT, elite_lev = LevT, is_king = TarIsKing})
                when MatchPowerT =< LimitMaxMatchPower
                andalso MatchPowerT >= LimitMinMatchPower
                andalso TarIsKing == IsKing
                andalso IdT =/= RoleId
                andalso IdT =/= LastId
                andalso Lev >= LimitLev
                andalso RoleZid == Zid
                -> {IdT, PowerT, ScoreT, LevT, AvatarIdT}
                               end),
            case get_match_roles(MLev, LimitScore, DoFun, TabLists, MatchList) of
                {IdT, PowerT, ScoreT, LevT, AvatarIdT} ->
                    {IdT, PowerT, ScoreT, LevT, AvatarIdT};
                L ->
                    case length(L) >= 50 of
                        true ->
                            do_match2(MLev, LimitScore, L, 2);
                        _ ->
                            do_match({RoleId, MatchPower, MLev, LimitScore, L, IsKing, Round + 1, LastId, RoleZid})
                    end
            end
    end.
%%    case length(L) >= 50 of
%%        true ->
%%            OldNum = length(MatchList),
%%            NewMacth = [{IdT, PowerT, ScoreT, LevT, AvatarIdT} || {IdT, PowerT, ScoreT, LevT, AvatarIdT}<- L, not lists:keymember(IdT, 1, MatchList)],
%%            L2 = list_util:rand_more(NewMacth, 50 - OldNum) ++ MatchList,
%%            do_match2(MLev, LimitScore, L2, 1);
%%        _ ->
%%            do_match({RoleId, MatchPower, MLev, LimitScore, L, IsKing, Round + 1, LastId})
%%    end.
get_match_roles(_MLev, _LimitScore, _DoFun, [], MatchList) -> MatchList;
get_match_roles(_MLev, _LimitScore, _DoFun, _, MatchList) when length(MatchList) >= 50 -> MatchList;
get_match_roles(MLev, LimitScore, DoFun, [TabName | TabLists], MatchList) ->
    case ets:select(TabName, DoFun, 50 - length(MatchList)) of
        {L, _} ->
            NewMatchList = MatchList ++ L,
            ScoreRios = arena_elite_data:get_macth_limit_score(MLev),
            {_, MinScoreRio, MaxScoreRio} = list_util:keyfind(1, 1, ScoreRios, {1, -1000, 100000}),
            LimitMinScore = trunc((1000 + MinScoreRio) * LimitScore * 0.001),
            LimitMaxScore = trunc((1000 + MaxScoreRio) * 0.001 * max(LimitScore, 1)),
            ?DEBUG("轮次~w===LimitScore = ~w LimitMinScore=~w LimitMaxScore=~w===匹配列表长度~w", [1, LimitScore, LimitMinScore, LimitMaxScore, length(NewMatchList)]),
            case [{Id, Power, Score, Lev, AvatarId} || {Id, Power, Score, Lev, AvatarId} <- NewMatchList, Score >= LimitMinScore andalso Score =< LimitMaxScore] of
                Temp = [_|_] ->
                    {IdT, PowerT, ScoreT, LevT, AvatarIdT} = list_util:rand(Temp),
                    ?DEBUG("匹配结果~w", [{IdT, PowerT, ScoreT, LevT, AvatarIdT}]),
                    {IdT, PowerT, ScoreT, LevT, AvatarIdT};
                _ ->
                    get_match_roles(MLev, LimitScore, DoFun, TabLists, NewMatchList)
            end;
        _ -> get_match_roles(MLev, LimitScore, DoFun, TabLists, MatchList)
    end.

%%do_match2(_MLev, _LimitScore, MatchList, Round) when Round > 6 ->
%%    list_util:rand(MatchList);
do_match2(MLev, LimitScore, MatchList, Round) ->
    ScoreRios = arena_elite_data:get_macth_limit_score(MLev),
    case Round > length(ScoreRios) of
        true ->
            list_util:rand(MatchList);
        _ ->
            {_, MinScoreRio, MaxScoreRio} = list_util:keyfind(Round, 1, ScoreRios, {Round, -1000, 100000}),
            LimitMinScore = trunc((1000 + MinScoreRio) * LimitScore * 0.001),
            LimitMaxScore = trunc((1000 + MaxScoreRio) * 0.001 * max(LimitScore, 1)),
            ?DEBUG("轮次~w===LimitScore = ~w LimitMinScore=~w LimitMaxScore=~w===匹配列表长度~w", [Round, LimitScore, LimitMinScore, LimitMaxScore, length(MatchList)]),

            case [{Id, Power, Score, Lev, AvatarId} || {Id, Power, Score, Lev, AvatarId} <- MatchList, Score >= LimitMinScore andalso Score =< LimitMaxScore] of
                L = [_|_] ->
                    {IdT, PowerT, ScoreT, LevT, AvatarIdT} = list_util:rand(L),
                    ?DEBUG("匹配结果~w", [{IdT, PowerT, ScoreT, LevT, AvatarIdT}]),
                    {IdT, PowerT, ScoreT, LevT, AvatarIdT};
                _ ->
                    do_match2(MLev, LimitScore, MatchList, Round + 1)
            end
    end.

%%do_match({_RoleId, _LimitPower, _MLev, _LimitScore, DoTabs, _IsKing, _Round}) when length(DoTabs) >= 20 ->
%%    false;
%%do_match({RoleId, LimitPower, MLev, LimitScore, DoTabs, IsKing, Round}) ->
%%    ScoreRios = arena_elite_data:get_macth_limit_score(MLev),
%%    {_, MinScoreRio, MaxScoreRio} = list_util:keyfind(Round, 1, ScoreRios, {Round, -1000, 100000}),
%%
%%    LimitMinScore = trunc((1000 + MinScoreRio) * LimitPower * 0.001),
%%    LimitMaxScore = trunc((1000 + MaxScoreRio) * 0.001 * max(LimitPower, 1)),
%%
%%    RandTabs = lists:seq(1, 20) -- DoTabs,
%%    TabId = list_util:rand(RandTabs),
%%    DoTabName = c_arena_elite_mgr:tab(TabId),
%%
%%    LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
%%
%%    ?DEBUG("RoleId=~w=对手战力== Round=~w power = ~w score=~w min_score=~w max_score=~w IsKing=~w", [RoleId, Round, LimitPower, LimitScore, LimitMinScore, LimitMaxScore, IsKing]),
%%    Fun = ets:fun2ms(fun(#c_e_role{id = IdT, lev = Lev, power = PowerT, avatar_id = AvatarIdT, match_power = MatchPowerT, score = ScoreT, elite_lev = LevT, is_king = TarIsKing})
%%        when MatchPowerT =< LimitMaxScore
%%        andalso MatchPowerT >= LimitMinScore
%%        andalso TarIsKing == IsKing
%%        andalso IdT =/= RoleId
%%        andalso Lev >= LimitLev
%%        -> {IdT, PowerT, ScoreT, LevT, AvatarIdT, MatchPowerT} end),
%%    case ets:select(DoTabName, Fun, 1) of
%%        {[{TarRoleId, TarPower, TarScore, TarLev, TarAvatarId, MatchPower}|_], _} ->
%%            ?DEBUG("=对手战力==~w", [{TarRoleId, TarPower, MatchPower, Round}]),
%%            {TarRoleId, TarPower, TarScore, TarLev, TarAvatarId};
%%        _ when length(RandTabs) =< 1 ->
%%            false;
%%        _ ->
%%            do_match({RoleId, LimitPower, MLev, LimitScore, [TabId | DoTabs], IsKing, Round})
%%    end.