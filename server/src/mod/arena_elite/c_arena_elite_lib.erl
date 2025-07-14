%%----------------------------------------------------
%% 精英赛中央服分战区计算
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_arena_elite_lib).
-export([
    calc_zone/1
    ,get_join_num/0
    ,calc_new_srv_zone/1
    ,get_srv_zone_id/1
    ,get_zone_rank/1
    ,get_zone_log/1
    ,get_zone_hall_log/1
    ,get_zone_info/0
    ,get_zone_info2/0
    ,get_period_zone_info/0
    ,update_period_zone_info/1

    ,get_role_ranks/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").

%% @doc 获取角色排名
get_role_ranks(Id, ZoneId) ->
    case catch ets:lookup(c_arena_elite_rank2, ZoneId) of
        [{_, L}|_] ->
            case lists:keyfind(Id, #arena_elite_rank.id, L) of
                #arena_elite_rank{rank = Rank} -> Rank;
                _ -> 0
            end;
        _ -> []
    end.

%% @doc 获取游戏服战区信息
get_zone_info2() ->
    case catch ets:lookup(c_arena_elite_other, arena_elite_zone_info) of
        [{_, L}|_] ->
            L2 = [{ZoneId, Num, lists:keysort(3, [{Sid, Num2, OpenTime}||#c_elite_srv_info{sid = Sid, num = Num2, open_time = OpenTime}<-LTemp])}||{ZoneId, Num, LTemp}<- L],
            ?INFO("战区分配情况:~p", [L2]),
            ok;
        _ -> ok
    end.

%% @doc 获取游戏服参与人数
get_join_num() ->
    ets:tab2list(c_arena_elite_zone_srv_info).

%% @doc 获取游戏服战区id
get_srv_zone_id(Sid) ->
    case catch ets:lookup(c_arena_elite_zone_info, Sid) of
        [{_, ZoneId}|_] -> ZoneId;
        _ -> no_calc_zone
    end.

%% @doc 获取游戏服战区信息
get_zone_info() ->
    case catch ets:lookup(c_arena_elite_other, arena_elite_zone_info) of
        [{_, L}|_] -> L;
        _ -> []
    end.

%% @doc 获取游戏服战区信息
get_period_zone_info() ->
    case catch ets:lookup(c_arena_elite_other, arena_elite_period_zone_info) of
        [{_, L}|_] -> L;
        _ -> []
    end.
update_period_zone_info({Period, ZoneId}) ->
    L = get_period_zone_info(),
    NewL = lists:keystore(Period, 1, L, {Period, ZoneId}),
    ets:insert(c_arena_elite_other, {arena_elite_period_zone_info, NewL}),
    dets:insert(c_arena_elite_other, {arena_elite_period_zone_info, NewL}).

%% @doc 重新计算战区
calc_zone(Period) ->
    List = get_join_num(),
    LimitLev = arena_elite_data:get_constant(open_world_lev_limit),
    {ZoneList, SrvZoneInfo} = calc_zone(lists:keysort(#c_elite_srv_info.open_time, List), LimitLev, {1, 0, []}, [], []),
    update_zone_info(ZoneList),
    update_zone_srv_info(SrvZoneInfo),
    MaxZoneId = case ZoneList of
                    [_|_] -> lists:max([ZonId || {ZonId, _, _}<- ZoneList]);
                    _ -> 1
                end,
    update_period_zone_info({Period, MaxZoneId}).
calc_zone([], _LimitLev, {ZoneId, ZNum, List}, ZoneList, SrvZoneList) ->
    LimitSrvNum = arena_elite_data:get_constant(new_area_severnum_limit),
    {AddZoneList, NSrvZoneList} = do_calc_last_zone(lists:keysort(#c_elite_srv_info.open_time, List), ZoneId, ZNum, SrvZoneList, LimitSrvNum, []),
    {ZoneList ++ AddZoneList, NSrvZoneList};
calc_zone([Srv = #c_elite_srv_info{sid = Sid, num = SNum} | List], LimitWorldLev, {ZoneId, ZNum, SrvList}, ZoneList, SrvZoneList) ->
    LimitNum = arena_elite_data:get_constant(area_activityplayer_condition),
    case ZNum >= LimitNum of
        true ->
            calc_zone(List, LimitWorldLev, {ZoneId+1, SNum, [Srv]}, [{ZoneId, ZNum, SrvList} | ZoneList], [{Sid, ZoneId + 1} | SrvZoneList]);
        _ ->
            calc_zone(List, LimitWorldLev, {ZoneId, ZNum + SNum, [Srv | SrvList]}, ZoneList, [{Sid, ZoneId} | SrvZoneList])
    end.
do_calc_last_zone([], _ZoneId, _ZNum, SrvZoneList, _LimitSrvNum, L1) ->
    {L1, SrvZoneList};
do_calc_last_zone(List, ZoneId, ZNum, SrvZoneList, LimitSrvNum, L1) when length(List) =< LimitSrvNum ->
    NSrvZoneList = to_new_srv_zone(SrvZoneList, List, ZoneId),
    {[{ZoneId, ZNum, List} | L1], NSrvZoneList};
do_calc_last_zone(List, ZoneId, ZNum, SrvZoneList, LimitSrvNum, L1) ->
    {L, Others} = list_util:split(LimitSrvNum, List),
    NSrvZoneList = to_new_srv_zone(SrvZoneList, L, ZoneId),
    Num = lists:sum([T || #c_elite_srv_info{num = T} <- L]),
    do_calc_last_zone(Others, ZoneId + 1, ZNum - Num, NSrvZoneList, LimitSrvNum, [{ZoneId, Num, L} | L1]).
to_new_srv_zone(SrvZoneList, L, NewZoneId) ->
    Fun = fun({Sid, ZonIdId}, Acc) ->
        case lists:keymember(Sid, #c_elite_srv_info.sid, L) of
            true ->
                [{Sid, NewZoneId} | Acc];
            _ ->
                [{Sid, ZonIdId} | Acc]
        end
    end,
    lists:foldl(Fun, [], SrvZoneList).

%% @doc 新服计算战区
calc_new_srv_zone(Info = #c_elite_srv_info{sid = Sid, num = SNum}) ->
    List = get_zone_info(),
    LimitSrvNum = arena_elite_data:get_constant(new_area_severnum_limit),
    MaxZoneId =
        case List of
            [_|_] -> lists:max([ZonId || {ZonId, _Num, _SrvInfos}<- List]);
            _ ->
                1
        end,
    {NewZonId, NewNum, NewSrvInfos} =
    case lists:keyfind(MaxZoneId, 1, List) of
        {MaxZoneId, Num, SrvInfos} when length(SrvInfos) < LimitSrvNum ->
            {MaxZoneId, Num + SNum, [Info | SrvInfos]};
        _ ->
            {MaxZoneId+1, SNum, [Info]}
    end,
    NewList = lists:keystore(NewZonId, 1, List, {NewZonId, NewNum, NewSrvInfos}),
    update_zone_info(NewList),
    update_zone_srv_info({Sid, NewZonId}),
    {NewZonId, NewZonId > MaxZoneId}.

%% @doc 获取指定战区排行榜
get_zone_rank(Sid) ->
    ZoneId = get_srv_zone_id(Sid),
    case catch ets:lookup(c_arena_elite_rank2, ZoneId) of
        [{_, L}|_] -> L;
        _ -> []
    end.

%% @doc 获取指定战区排行榜
get_zone_log(ZoneId) ->
    case catch ets:lookup(c_arena_elite_log2, ZoneId) of
        [{_, L}|_] -> L;
        _ -> []
    end.

%% @doc 获取指定战区排行榜
get_zone_hall_log(ZoneId) ->
    case catch ets:lookup(c_arena_elite_log_hall2, ZoneId) of
        [{_, L}|_] -> L;
        _ -> []
    end.

update_zone_info(ZoneList) ->
    ets:insert(c_arena_elite_other, {arena_elite_zone_info, ZoneList}),
    dets:insert(c_arena_elite_other, {arena_elite_zone_info, ZoneList}).
update_zone_srv_info(SrvZoneInfo) ->
    ets:insert(c_arena_elite_zone_info, SrvZoneInfo),
    dets:insert(c_arena_elite_zone_info, SrvZoneInfo).
