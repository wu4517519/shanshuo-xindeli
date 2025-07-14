%%----------------------------------------------------
%% 勇者夺宝
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_holiday_snatch_lib).
-export([
    calc_zone/0
    ,get_zone_id/1
    ,get_pid/1
    ,get_srvs/1
    ,get_log/1
    ,calc_zone/6
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_snatch.hrl").

%% @doc 通过sid获取zid
-spec get_log(pos_integer()) -> list().
get_log(Zid) ->
    case catch ets:lookup(c_holiday_snatch_zone_log, Zid) of
        [{Zid, Logs} |_] -> Logs;
        _ -> []
    end.

%% @doc 通过sid获取zid
-spec get_zone_id(binary()) -> pos_integer().
get_zone_id(Sid) ->
    case ets:lookup(c_holiday_snatch_srv_info, Sid) of
        [{Sid, ZoneId}|_] -> ZoneId;
        _ ->
            case ets:lookup(c_holiday_snatch_other, max_zone_id) of
                [{_, ZoneId}] ->
                    update_zone_info(ZoneId, Sid),
                    ZoneId;
                _ -> 0
            end
    end.
update_zone_info(Zid, Sid) ->
    case ets:lookup(c_holiday_snatch_zone_info, Zid) of
        [{Zid, Num, Sids}|_] ->
            c_holiday_snatch_mgr:update_ets(c_holiday_snatch_zone_info, {Zid, Num, [Sid | Sids]}, all);
        _ -> ok
    end.

%% @doc 通过zid获取[sid]
-spec get_srvs(pos_integer()) -> list().
get_srvs(Zid) ->
    case ets:lookup(c_holiday_snatch_zone_info, Zid) of
        [{Zid, _Num, Sids}|_] -> Sids;
        _ ->
            []
    end.

%% @doc 通过zid获取pid
-spec get_pid(pos_integer()) -> pid().
get_pid(ZoneId) ->
    case ets:match_object(c_holiday_snatch_pids, {_ = '_', ZoneId}) of
        [{Pid, ZoneId}|_] -> Pid;
        _ -> 0
    end.

%% @doc 重新计算分组
calc_zone() ->
    List = ets:tab2list(c_holiday_snatch_role),
    LimitNum = holiday_snatch_data:get_constant(group_limit),

    Now = date:unixtime(),
    Fun = fun(Info = #holiday_snatch_role_info{sid = SidT, open_srv_time = OpenTime}, {Acc1, Acc2}) ->
        OpenZeroTime = date:unixtime({zero, OpenTime}),
        OpenDay = date:day_diff(OpenZeroTime, Now) + 1,
        case OpenDay > 7 of
            true ->
                {[Info | Acc1], Acc2};
            _ ->
                {Acc1, [SidT | Acc2]}
        end
    end,
    {List1, OtherSrvs} = lists:foldl(Fun, {[], []}, List),

    {ZoneList, SList, MaxZoneId} = calc_zone(lists:keysort(#holiday_snatch_role_info.open_srv_time, List1), LimitNum, {1, 0, []}, [], [], OtherSrvs),
    c_holiday_snatch_mgr:update_ets(c_holiday_snatch_zone_info, ZoneList, reset_all),
    c_holiday_snatch_mgr:update_ets(c_holiday_snatch_srv_info, SList, reset_all),
    c_holiday_snatch_mgr:update_ets(c_holiday_snatch_other, {max_zone_id, MaxZoneId}, all),
    MaxZoneId.
calc_zone([], _LimitNum, {ZoneId, Num, SrvsT}, L, L2, OtherSrvs) ->
    Srvs = lists:usort(SrvsT ++ OtherSrvs),
    MinNum = holiday_snatch_data:get_constant(zone_min_num),
    case Num < MinNum of
        true ->
            ?INFO("勇者夺宝最后一组分组时，人数小于最小要求人数, 合并到前一组:~w", [{ZoneId, Num}]),
            case lists:keyfind(ZoneId - 1, 1, L) of
                {LastZone, NumT, SrvsT2} ->
                    {lists:keystore(LastZone, 1, L, {LastZone, Num + NumT, Srvs ++ SrvsT2}), [{Sid, LastZone} || Sid <- Srvs] ++ L2, LastZone};
                _ ->
                    ?INFO("勇者夺宝最后一组分组时，人数小于最小要求人数, 找不到前一组数据，取当前分组:~w", [{ZoneId, Num, lists:keyfind(ZoneId - 1, 1, L)}]),
                    {[{ZoneId, Num, Srvs} | L], [{Sid, ZoneId} || Sid <- Srvs] ++ L2, ZoneId}
            end;
        _ ->
            {[{ZoneId, Num, Srvs} | L], [{Sid, ZoneId} || Sid <- Srvs] ++ L2, ZoneId}
    end;
calc_zone([#holiday_snatch_role_info{sid = Sid, num = Num}|Other], LimitNum, {ZoneId, ZNum, Srvs}, L, L2, OtherSrvs) ->
    case ZNum >= LimitNum of
        true ->
            calc_zone(Other, LimitNum, {ZoneId + 1, Num, [Sid]}, [{ZoneId, ZNum, Srvs}|L], [{SidT, ZoneId} || SidT <- Srvs] ++ L2, OtherSrvs);
        _ ->
            calc_zone(Other, LimitNum, {ZoneId, ZNum + Num, [Sid | Srvs]}, L, L2, OtherSrvs)
    end.