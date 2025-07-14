%%----------------------------------------------------
%% 巅峰冠军赛中央服接口
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_arena_peak_champion_lib).
-export([
    calc_zone/1
    ,calc_zone/5
    ,calc_group_info/2
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_peak_champion.hrl").

get_srv_list([], _, L) -> L;
get_srv_list([MainId | Other], List, L) ->
    case lists:keyfind(MainId, 1, List) of
        {_, TempList, _} ->
            get_srv_list(Other, List, TempList ++ L);
        _ ->
            get_srv_list(Other, List, L)
    end.

%% @doc 战区计算
calc_zone(Period) ->
    List = ets:tab2list(c_arena_peak_champion_group_info),
    ?INFO("巅峰冠军战区计算:~w", [length(List)]),
    case calc_group_info(List, []) of
        {ok, L} ->
            CalcList = lists:reverse(lists:keysort(3, L)),
            MaxNum = arena_peak_champion_data:get_constant(division_members_normal),
            {ZoneList, SrvZoneInfo} = calc_zone(CalcList, MaxNum, {1, 0, [], []}, [], []),
            ZoneInfo = [#c_arena_zone_info{
                zone_id = ZoneId
                ,main_id = lists:last(GroupMainIds)
                ,main_list = GroupMainIds
                ,srv_lists = get_srv_list(GroupMainIds, List, [])
                ,num = ZNum
                }|| {ZoneId, ZNum, GroupMainIds, SrvList}<- ZoneList],
            NewSrvZoneInfo = [{{Sid, Period}, SZoneId} || {Sid, SZoneId}<- SrvZoneInfo],
            ets:delete_all_objects(c_arena_peak_champion_zone),
            dets:delete_all_objects(c_arena_peak_champion_zone),
            ets:insert(c_arena_peak_champion_zone, ZoneInfo),
            dets:insert(c_arena_peak_champion_zone, ZoneInfo),
%%            ets:delete_all_objects(c_arena_peak_champion_srv_zone),
%%            dets:delete_all_objects(c_arena_peak_champion_srv_zone),
            ets:insert(c_arena_peak_champion_srv_zone, NewSrvZoneInfo),
            dets:insert(c_arena_peak_champion_srv_zone, NewSrvZoneInfo),
            ZoneInfo;
        _ ->
            false
    end.
calc_zone([], _MaxNum, {ZoneId, ZNum, GroupMainIds, SrvList}, [], SrvZoneList) ->
    ?INFO("巅峰冠军赛剩余战区信息:~w", [{ZoneId, ZNum, GroupMainIds, SrvList}]),
    NewZoneList = [{ZoneId, ZNum, GroupMainIds, SrvList}],
    NewSrvZoneList = [{Sid, ZoneId} || Sid <- SrvList],
    {NewZoneList, NewSrvZoneList};
calc_zone([], _MaxNum, {ZoneId, ZNum, GroupMainIds, SrvList}, AllZoneList = [{LastZoneId, LastNum, LastGroupMainIds, LastSrvList} | ZoneList], SrvZoneList) ->
    ?INFO("巅峰冠军赛剩余战区信息:~w", [{ZoneId, ZNum, GroupMainIds, SrvList}]),
    LimitNum = arena_peak_champion_data:get_constant(division_members_limit),
    {NewZoneList, NewSrvZoneList} =
    case ZNum >= LimitNum of
        true ->
            {[{ZoneId, ZNum, GroupMainIds, SrvList} | AllZoneList], [{Sid, ZoneId} || Sid <- SrvList] ++ SrvZoneList};
        _ ->
            {[{LastZoneId, LastNum + ZNum, LastGroupMainIds ++ GroupMainIds, LastSrvList ++ SrvList} | ZoneList], [{Sid, LastZoneId} || Sid <- SrvList] ++ SrvZoneList}
    end,
    {NewZoneList, NewSrvZoneList};
calc_zone(CalcList, MaxNum, {ZoneId, ZNum, GroupMainIds, SrvList}, ZoneList, SrvZoneList) when ZNum >= MaxNum->
    NewZoneList = [{ZoneId, ZNum, GroupMainIds, SrvList} | ZoneList],
    NewSrvZoneList = [{Sid, ZoneId} || Sid <- SrvList] ++ SrvZoneList,
    calc_zone(CalcList, MaxNum, {ZoneId + 1, 0, [], []}, NewZoneList, NewSrvZoneList);
calc_zone([{SrvId, Srvs, _WorldLev, Num} | Others], MaxNum, {ZoneId, ZNum, GroupMainIds, SrvList}, ZoneList, SrvZoneList) ->
    calc_zone(Others, MaxNum, {ZoneId, ZNum + Num, [SrvId | GroupMainIds], SrvList ++ Srvs}, ZoneList, SrvZoneList).

% 计算出组详细信息
calc_group_info([], L) ->
    AllNum = lists:sum([Num || {_, _, _, Num} <- L]),
    ?INFO("巅峰冠军战区计算:~w", [AllNum]),
    case AllNum < arena_peak_champion_data:get_constant(division_members_limit) of
        true -> false;
        _ -> {ok, L}
    end;
calc_group_info([{_SrvId, [], _Num} | Other], L) ->
    calc_group_info(Other, L);
calc_group_info([{SrvId, GroupSrvs, Num} | Other], L) ->
    case calc_group_srv_info(GroupSrvs, [], 0) of
        {ok, Srvs,WorldLev} ->
            calc_group_info(Other, [{SrvId, Srvs, util:ceil(WorldLev/length(GroupSrvs)), Num} | L]);
        {false, Msg} ->
            {false, Msg};
        _ ->
            {false, ?T("参数错误")}
    end.
calc_group_srv_info([], Srvs, WorldLev) -> {ok, Srvs, WorldLev};
calc_group_srv_info([Sid | Other], Srvs, AllWorldLev) ->
    case ets:lookup(c_arena_peak_champion_srv_info, Sid) of
        [{Sid, WorldLev, _OPenTime, MergeSrvs}|_] ->
            calc_group_srv_info(Other, Srvs ++ MergeSrvs, AllWorldLev + WorldLev);
        _ ->
            ?ERR("服务器：~w, 未上传巅峰赛所需服务器信息", [Sid]),
            false
    end.