%%----------------------------------------------------
% 个推信息处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(getui).
-export([
    online/1
    ,offline/1
    ,is_open/0
    ,deal_getui_msg/1
    ,batch_send_msg/3
]).
-include("common.hrl").
-include("role.hrl").
-include("getui.hrl").
-include("dungeon.hrl").
-include("assets.hrl").
-include("boss.hrl").

%% @doc 角色登录
-spec online(#role{}) -> ok | {ok, #role{}}.
online(#role{id = RoleId, m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}) when MaxDunId > 0 ->
    ets:delete(getui_msg, {RoleId, ?getui_type_bag}),
    ets:delete(getui_msg, {RoleId, ?getui_type_energy}),
    ets:delete(getui_msg, {RoleId, ?getui_type_world_boss}),
    ets:delete(getui_msg, {RoleId, ?getui_type_dun_hook}),
    ok;
online(_Role) ->
    ok.

%% @doc 退出登录
-spec offline(#role{}) -> ok | {ok, #role{}}.
offline(Role = #role{m_dungeon = #m_dungeon{max_dun_id = MaxDunId}}) when MaxDunId > 0 ->
    Now = date:unixtime(),
    %% set_getui_msg_timer(?getui_type_bag, Role, Now),
    %% set_getui_msg_timer(?getui_type_energy, Role, Now),
    %% set_getui_msg_timer(?getui_type_world_boss, Role, Now),
    %% set_getui_msg_timer(?getui_type_dun_hook, Role, Now),
    ok;
offline(_Role) ->
    ok.

%% @doc 设置个推消息定时器
%% set_getui_msg_timer(Type = ?getui_type_bag, Role = #role{id = RoleId, name = Name}, Now) ->
%%     case dungeon:get_item_speed(Role) of 
%%         {0, _} -> ok;
%%         {Sec, _} ->
%%             FreeNum = package:free(Role#role.p_eqm),
%%             FullTime = Now +  Sec * FreeNum + 1200,
%%             ets:insert(getui_msg, #getui_msg{id = {RoleId, Type}, name = Name, timeout = FullTime})
%%     end;
set_getui_msg_timer(Type = ?getui_type_energy, #role{id = RoleId, name = Name, m_dungeon = #m_dungeon{max_dun_id = MaxDunId}, assets = #assets{energy = Energy}}, Now) ->
    #dungeon_data{hook_items = HookItems, energy_max = EnergyMax} = dungeon_data:get(max(MaxDunId, ?dun_first_id)),
    case list_util:keyfind(?assets_energy, HookItems, 0) of 
        0 -> ok;
        MinuEnergy ->
            FullTime = Now + (EnergyMax - Energy) div MinuEnergy * 60 + 300,
            ets:insert(getui_msg, #getui_msg{id = {RoleId, Type}, name = Name, timeout = FullTime})
    end;
%% set_getui_msg_timer(Type = ?getui_type_world_boss, #role{id = RoleId, name = Name, m_boss = #m_boss{world_can_num = CanNum, world_num_time = StartTime}}, Now) when StartTime > 0 ->
%%     Num = max(0, boss_data:get_const(limit_time) - CanNum),
%%     case Num > 0 of 
%%         true -> %% 原本已满就不管了
%%             FullTime = Now + Num * boss_data:get_const(renew_time) - (Now - StartTime) + 300,
%%             ets:insert(getui_msg, #getui_msg{id = {RoleId, Type}, name = Name, timeout = FullTime});
%%         _ -> pass
%%     end;
set_getui_msg_timer(Type = ?getui_type_dun_hook, #role{id = RoleId, name = Name, m_dungeon = #m_dungeon{acc_hook_time = AccHookTime, max_dun_id = MaxDunId}}, Now) when MaxDunId > 0 ->
    Time = max(180, dungeon_data:get_const(income_receipt_time) - AccHookTime),
    FullTime = Now + Time,
    ets:insert(getui_msg, #getui_msg{id = {RoleId, Type}, name = Name, timeout = FullTime});
set_getui_msg_timer(_Type, _Role, _Now) ->
    ok.

%% @doc 是否开启个推处理
-spec is_open() -> true | false.
is_open() ->
    case sys_env:get(platform) of 
        "local" -> false;
        "lab" -> false;
        "dev" -> false;
        "verifyios" -> false;
        _ -> true
    end.

%% @doc 个推信息处理
-spec deal_getui_msg(#getui_msg{}) -> ok.
deal_getui_msg(GetuiMsg) ->
    case is_open() of 
        true -> do_deal_getui_msg(GetuiMsg);
        _ -> pass 
    end.
do_deal_getui_msg(#getui_msg{id = {RoleId, ?getui_type_bag}, name = Name}) ->
    getui_mgr:send_msg(RoleId, ?T("装备可熔炼"), util:fbin(?T("亲爱的冒险者大人，您在【~ts】的【~ts】背包已满，上线熔炼即可获得精炼石咯!!!"), [sys_env:get(zone_name), Name]));
do_deal_getui_msg(#getui_msg{id = {RoleId, ?getui_type_energy}, name = Name}) ->
    getui_mgr:send_msg(RoleId, ?T("冒险可探索"), util:fbin(?T("亲爱的冒险者大人，您在【~ts】的【~ts】冒险情报已满，上线即可冒险，获得更多金币和宝物哟!!!"), [sys_env:get(zone_name), Name]));
do_deal_getui_msg(#getui_msg{id = {RoleId, ?getui_type_world_boss}, name = Name}) ->
    getui_mgr:send_msg(RoleId, ?T("世界Boss可挑战"), util:fbin(?T("亲爱的冒险者大人，您在【~ts】的【~ts】世界Boss挑战次数已满，上线即可挑战，获得更多橙装碎片!!!"), [sys_env:get(zone_name), Name]));
do_deal_getui_msg(#getui_msg{id = {RoleId, ?getui_type_dun_hook}, name = Name}) ->
    getui_mgr:send_msg(RoleId, ?T("挂机收益将满"), util:fbin(?T("亲爱的冒险者大人，您在【~ts]的【~ts】挂机收益即将达到上限，请尽快前往出击界面领取!!!"), [sys_env:get(zone_name), Name]));
do_deal_getui_msg(GetuiMsg) ->
    ?ERR("个推信息匹配不到处理方法:~w", [GetuiMsg]).

%% @doc 批量推送信息
-spec batch_send_msg(pos_integer(), binary(), binary()) -> ok.
batch_send_msg(Type, Title, Msg) ->
    case is_open() of 
        true ->
            spawn(fun() -> do_batch_send_msg(Type, Title, Msg) end);
        _ -> pass 
    end.
do_batch_send_msg(?getui_type_batch_champion, Title, Msg) ->
    case db:get_all("select getui_cid, package_name, os_name from role where lev >= 20 and getui_cid != '' and logout_time > ?", [date:unixtime() - ?day_s(3)]) of 
        {ok, L} ->
            do_batch_send_msg(L, Title, Msg);
        _Err ->
            ?ERR("发送个推信息失败:~w", [_Err]) 
    end;
do_batch_send_msg(List, Title, Msg) ->
    L1 = [{getui_mgr:get_appid(OsName, PackageName), GetuiCid} || [GetuiCid, PackageName, OsName] <- List],
    do_batch_send_msg_(L1, Title, Msg).
do_batch_send_msg_(List = [{AppId, _Cid} | _T], Title, Msg) ->
    L1 = [Cid || {AppId1, Cid} <- List, AppId =:= AppId1], %% 同一个appid 才能作一批处理
    L2 = [I || I = {AppId1, _} <- List, AppId =/= AppId1],
    log_http:send_getui(AppId, L1, Title, Msg),
    do_batch_send_msg_(L2, Title, Msg);
do_batch_send_msg_([], _Title, _Msg) ->
    ok.
