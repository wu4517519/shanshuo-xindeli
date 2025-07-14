%%----------------------------------------------------
%% 年兽
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian).
-export([
    update_event/2
    ,zero_flush/1
    ,get_update_list/2
    ,enter_map/1
    ,push/2
    ,push/3
    ,moveto/2
    ,commit_tribute/2
    ,buy_monster_time/2
    ,init/0
    ,collection/3
    ,gm_reset/1
    ,save_face/2
    ,fireworks/1
    ,gm_reset_time/1
    ,reset_combat_time/1
    ,check_gold_num/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_nian.hrl").
-include("holiday.hrl").
-include("map.hrl").
-include("role_online.hrl").
-include("trigger.hrl").
-include("activity.hrl").
-include("home.hrl").
-include("var.hrl").

%%修复限时年兽没有重置次数的玩家
reset_combat_time(Role = #role{m_holiday_nian = HolidayNian}) ->
    FreeTime = ?holiday_nian_timer_monster_free_time,
    NewHolidayNian = HolidayNian#m_holiday_nian{timer_monster_combat_time = {FreeTime, 0}},
    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
    {ok, NewRole}.

%%gm重置次数
gm_reset_time(Role = #role{m_holiday_nian = HolidayNian}) ->
    NewHolidayNian = HolidayNian#m_holiday_nian{timer_monster_combat_time = {2, 0}, gold_monster_combat_time = {2, 0}},
    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
    NewRole.

%%gm重置
gm_reset(Role = #role{m_holiday_nian = HolidayNian}) ->
    NewHolidayNian = HolidayNian#m_holiday_nian{now = 0, tile_list = [], update_time = 0, red_packet_update_time = 0, timer_monster_update_time = 0, is_gold = ?false},
    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
    NewRole.

%% @doc 初始化
init() ->
    #m_holiday_nian{}.

check_gold_num(all) ->
    role_group:apply(world, {?MODULE, check_gold_num, []});
check_gold_num(Role = #role{m_holiday_nian = MHolidayNian = #m_holiday_nian{gold_monster_combat_time = {Num, BuyNum}}}) -> 
    case var:get_var(Role, other, gold_monster_rank_add_num, 0) of
        0 -> %% 修复后首次挑战
            Role1 = Role#role{m_holiday_nian = MHolidayNian#m_holiday_nian{gold_monster_combat_time = {Num + 1, BuyNum}}},
            ?INFO("角色[~ts]重置次数 gold_monster_rank_add_num ", [Role#role.name]),
            {ok, var:set_var(Role1, other, gold_monster_rank_add_num, 1)}; 
        _ ->
            {ok, Role}
    end.
%% check_gold_num(Role = #role{id = RoleId, m_holiday_nian = MHolidayNian = #m_holiday_nian{gold_monster_combat_time = {0, _}}}) -> 
%%     case var:get_var(Role, other, gold_monster_rank_dps_repair, 0) of
%%         0 -> %% 修复后首次挑战
%%             case holiday_nian_mgr:get_holiday_nian_timer_monster_rank() of
%%                 {_TimerMonsterRank, GoldMonsterRank} ->
%%                     case lists:keyfind(RoleId, #role_monster_rank.r_id, GoldMonsterRank) of
%%                         false ->
%%                             Role1 = Role#role{m_holiday_nian = MHolidayNian#m_holiday_nian{gold_monster_combat_time = {?holiday_nian_gold_monster_free_time, 0}}},
%%                             ?INFO("角色[~ts]重置次数 gold_monster_rank_dps_repaire ", [Role#role.name]),
%%                             {ok, var:set_var(Role1, other, gold_monster_rank_dps_repair, 1)}; 
%%                         _ ->
%%                             {ok, var:set_var(Role, other, gold_monster_rank_dps_repair, 1)} 
%%                     end;
%%                 _ ->
%%                     ?ERR("获取排行榜信息失败", []),
%%                     {ok, Role} 
%%             end;
%%         _ ->
%%             {ok, Role}
%%     end;
%% check_gold_num(Role) ->
%%     {ok, var:set_var(Role, other, gold_monster_rank_dps_repair, 1)}.

%% @doc 0点判断是否有活动
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_nian = RoleNian = #m_holiday_nian{camp_id = CampId, now = Now, tile_list = TileList, update_time = UpdateTime,
    red_packet_update_time = RedPacketUpdateTime, timer_monster_update_time = TimerMonsterUpdateTime, map_id = MapId, bag = Bag, bag_next_id = BagNextId,
    power = Power, power_unixtime = PowerUnixtime, timer_monster_combat_time = TimerMonsterCombatTime, gold_monster_combat_time = GoldMonsterCombatTime,
    collection = Collection, is_gold = IsGold, face = Face, player = Players, player_unixtime = PlayerUnixTime}}) ->
    NewRole1 =
        case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            %%活动正常
            #holiday{camp_id = CampId} ->
                activity_self:set_activity(?activity_icon_holiday_nian, ?activity_status_start, []),
                Role;
            %%有新活动 初始化
            #holiday{camp_id = NewCampId} ->
                activity_self:set_activity(?activity_icon_holiday_nian, ?activity_status_start, []),
                GoldMonsterFreeTime = ?holiday_nian_gold_monster_free_time,
                DefaultFace = ?holiday_nian_default_face,
                NewRoleNian = RoleNian#m_holiday_nian{camp_id = NewCampId, now = 0, tile_list = [], update_time = 0, red_packet_update_time = 0, timer_monster_update_time = 0,
                    map_id = 0, bag = [], bag_next_id = 1, power = 0, power_unixtime = 0, timer_monster_combat_time = {0, 0}, gold_monster_combat_time = {GoldMonsterFreeTime, 0},
                    collection = [], is_gold = ?false, face = DefaultFace, player = [], player_unixtime = 0},
                NewRole = Role#role{m_holiday_nian = NewRoleNian},
                NewRole;
            %%活动结束
            _ ->
                activity_self:set_activity(?activity_icon_holiday_nian, ?activity_status_end, []),
                NewRole =
                    case CampId > 0 of
                        true ->
                            %%保存数据到old_data方便以后查看
                            NewRoleNian = RoleNian#m_holiday_nian{camp_id = 0, now = 0, tile_list = [], update_time = 0, red_packet_update_time = 0, timer_monster_update_time = 0,
                                map_id = 0, bag = [], bag_next_id = 1, power = 0, power_unixtime = 0, timer_monster_combat_time = {0, 0}, gold_monster_combat_time = {0, 0}, collection = [],
                                is_gold = ?false, face = [], player = [], player_unixtime = 0,
                                old_data = [CampId, Now, TileList, UpdateTime, RedPacketUpdateTime, TimerMonsterUpdateTime, MapId, Bag, BagNextId, Power, PowerUnixtime, TimerMonsterCombatTime,
                                    GoldMonsterCombatTime, Collection, IsGold, Face, Players, PlayerUnixTime]},
                            Role#role{m_holiday_nian = NewRoleNian};
                        _ ->
                            NewRoleNian = RoleNian#m_holiday_nian{camp_id = 0, now = 0, tile_list = [], update_time = 0, red_packet_update_time = 0, timer_monster_update_time = 0,
                                map_id = 0, bag = [], bag_next_id = 1, power = 0, power_unixtime = 0, timer_monster_combat_time = {0, 0}, gold_monster_combat_time = {0, 0}, collection = [],
                                is_gold = ?false, face = [], player = [], player_unixtime = 0},
                            Role#role{m_holiday_nian = NewRoleNian}
                    end,
                push(NewRole, 28223),
                push(NewRole, 28224),
                NewRole
        end,
    push(NewRole1, 28200),
    {ok, NewRole1}.

%% @doc 推送基本信息
-spec push(#role{}, pos_integer()) -> ok.
push(#role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}, m_home = #m_home{look_id = LookId, look_list = LookList}}, Code = 28200) ->
    case holiday_nian_mgr:get_holiday_nian() of
        #holiday_nian{val = Val, timer_event_list = TimerEventList, timer_monster_end_unixtime = EndUnixTime, last_red_packet_num = LastRedPacketNum, red_packet_radio = RedPacketRadio} ->
            Flag =
            case lists:member(?holiday_nian_timer_monster_group_id, TimerEventList) of
                true ->
                    ?true;
                _ ->
                    ?false
            end,
            MaxVal = holiday_nian_mgr:get_max_val(RedPacketRadio),
            MaxPacketNum = ?holiday_nian_red_packet_max_num,
            MaxPacketNum1 = round(MaxPacketNum * RedPacketRadio / 1000),
            sys_conn:pack_send(Code, {CampId, Val, MaxVal, Flag, EndUnixTime, LastRedPacketNum, MaxPacketNum1, LookId, LookList});
        _ ->
            ok
    end,
    ok;
push(#role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, Code = 28200) ->
    case holiday_nian_mgr:get_holiday_nian() of
        #holiday_nian{val = Val, timer_event_list = TimerEventList, timer_monster_end_unixtime = EndUnixTime, last_red_packet_num = LastRedPacketNum, red_packet_radio = RedPacketRadio} ->
            Flag =
                case lists:member(?holiday_nian_timer_monster_group_id, TimerEventList) of
                    true ->
                        ?true;
                    _ ->
                        ?false
                end,
            MaxVal = holiday_nian_mgr:get_max_val(RedPacketRadio),
            MaxPacketNum = ?holiday_nian_red_packet_max_num,
            MaxPacketNum1 = round(MaxPacketNum * RedPacketRadio / 1000),
            sys_conn:pack_send(Code, {CampId, Val, MaxVal, Flag, EndUnixTime, LastRedPacketNum, MaxPacketNum1, 0, []});
        _ ->
            ok
    end,
    ok;
push(#role{m_holiday_nian = #m_holiday_nian{now = Now, map_id = MapId, tile_list = TileList}}, Code = 28201) ->
    sys_conn:pack_send(Code, {Now, MapId, TileList}),
    ok;
push(#role{m_holiday_nian = #m_holiday_nian{collection = Collection}}, Code = 28217) ->
    CollectionList = holiday_nian_data:get_collection_list(),
    Now = date:unixtime(),
    PushCollection = push_collection(Now, CollectionList, Collection, []),
    sys_conn:pack_send(Code, {PushCollection}),
    ok;
push(#role{m_holiday_nian = #m_holiday_nian{face = Face}}, Code = 28220) ->
    sys_conn:pack_send(Code, {Face}),
    ok;
push(#role{m_holiday_nian = #m_holiday_nian{player = Players}}, Code = 28222) ->
    sys_conn:pack_send(Code, {Players}),
    ok;
push(Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId, tile_list = TileList, red_packet_update_time = RoleTime}}, Code = 28223) ->
    Flag =
        case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
            #holiday{camp_id = CampId} ->
                case TileList of
                    [] ->
                        ?false;
                    _ ->
                        case holiday_nian_mgr:get_holiday_nian() of
                            #holiday_nian{last_red_packet_num = Num, red_packet_update_time = Time} when Num > 0 ->
                                case RoleTime < Time of
                                    true ->
                                        ?true;
                                    _ ->
                                        case [1 || #nian_tile{evtid = EvtId, group_id = ?holiday_nian_red_packet_gruop_id} <- TileList, EvtId > 0] of
                                            [] ->
                                                ?false;
                                            _ ->
                                                ?true
                                        end
                                end;
                            _ ->
                                ?false
                        end
                end;
            _ ->
                ?false
        end,
    sys_conn:pack_send(Code, {Flag}),
    ok;
push(Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId, timer_monster_combat_time = {TimerCombatTime, _},
    timer_monster_update_time = RoleTimerTime, gold_monster_combat_time = {GoldCombatTime, _}}}, Code = 28224) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            case holiday_nian_mgr:get_holiday_nian() of
                #holiday_nian{timer_event_list = TimerEventList, timer_monster_time = TimerTime} ->
                    TimerFlag =
                        case lists:member(?holiday_nian_timer_monster_group_id, TimerEventList) of
                            true when RoleTimerTime < TimerTime ->
                                ?true;
                            true when TimerCombatTime > 0 ->
                                ?true;
                            _ ->
                                ?false
                        end,
                    GoldFlag =
                        case lists:member(?holiday_nian_gold_monster_group_id, TimerEventList) of
                            true when GoldCombatTime > 0 ->
                                ?true;
                            _ ->
                                ?false
                        end,
                    sys_conn:pack_send(Code, {TimerFlag, GoldFlag});
                _ ->
                    sys_conn:pack_send(Code, {?false, ?false})
            end;
        _ ->
            sys_conn:pack_send(Code, {?false, ?false})
    end,
    ok;
push(_, _) ->
    ok.

%% @doc 推送基本信息
-spec push(#role{}, pos_integer(), tuple()) -> ok.
push(#role{}, Code = 28200, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28205, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28209, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28210, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28213, {Type, Flag}) ->
    case holiday_nian_mgr:get_holiday_nian_timer_monster_rank() of
        {TimerMonsterRank, GoldMonsterRank} ->
            case Type of
                1 ->
                    case Flag of
                        ?false ->
                            TimerMonsterRank1 = lists:keysort(#role_monster_rank.rank, TimerMonsterRank),
                            NewDpsList = lists:sublist(TimerMonsterRank1, 3),
                            sys_conn:pack_send(Code, {NewDpsList});
                        _ ->
                            sys_conn:pack_send(Code, {TimerMonsterRank})
                    end;
                _ ->
                    case Flag of
                        ?false ->
                            GoldMonsterRank1 = lists:keysort(#role_monster_rank.rank, GoldMonsterRank),
                            NewDpsList = lists:sublist(GoldMonsterRank1, 3),
                            sys_conn:pack_send(Code, {NewDpsList});
                        _ ->
                            sys_conn:pack_send(Code, {GoldMonsterRank})
                    end
            end;
        _ ->
            ok
    end,
    ok;
push(#role{}, Code = 28214, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28215, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code = 28218, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_, _, _) ->
    ok.

%% @doc 刷新事件
-spec update_event(#role{}, pos_integer()) -> {ok, #role{}}.
update_event(Role = #role{m_holiday_nian = #m_holiday_nian{tile_list = []}}, _) ->
    {ok, Role};
update_event(Role, {UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime}) ->
    case check_update_event([holiday, first], Role) of
        ok ->
            {NewRole, PushList} = update_tile(Role, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnxitime, GoldMonsterEndUnixTime),
            push(NewRole, 28218, {PushList}),
            push(NewRole, 28224),
            {ok, NewRole};
        _ ->
            {ok, Role}
    end;
update_event(Role, _) ->
    {ok, Role}.

%% @doc 进入地图
-spec enter_map(#role{}) -> {ok, #role{}} | {false, string()}.
enter_map(Role = #role{max_power = MaxPower, m_holiday_nian = #m_holiday_nian{power_unixtime = UnixTime, player_unixtime = PlayerUnixTime}}) ->
    Now = date:unixtime(),
    case check_enter_map([holiday, update_time], Role, #{}) of
        %%第一次进入 需要生成地图再刷新事件
        {first, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime} ->
            %%生成地图
            case create_map(Role) of
                MapRole = #role{} ->
                    %%刷新事件
                    {UpdateRole = #role{m_holiday_nian = UpdateHolidayNain = #m_holiday_nian{tile_list = NewTileList}}, _PushList} =
                        update_tile(MapRole, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime),
                    %%找出生点
                    case lists:keyfind(?true, #nian_tile.is_born, NewTileList) of
                        #nian_tile{index = BornIndex} ->
                            Players = get_players(Role),
                            NewUpdateHolidayNain = UpdateHolidayNain#m_holiday_nian{now = BornIndex, power_unixtime = Now, power = MaxPower, player = Players, player_unixtime = Now},
                            NewUpdateRole = UpdateRole#role{m_holiday_nian = NewUpdateHolidayNain},
                            push(NewUpdateRole, 28201),
                            NewUpdateRole1 = role_trigger:fire(#evt_enter_nian{}, NewUpdateRole),
                            NewUpdateRole2 =
                            case var:get_var(NewUpdateRole1, day, ?var_day_holiday_nian_log, {?false, ?false}) of
                                {?false, DayFirstEvent} ->
                                    log:save(join, {NewUpdateRole1, ?LS("新年年兽"), ?LS("今日首次进入年兽地图")}),
                                    var:set_var(NewUpdateRole1, day, ?var_day_holiday_nian_log, {?true, DayFirstEvent});
                                _ ->
                                    NewUpdateRole1
                            end,
                            {ok, NewUpdateRole2, ?true};
                        _ ->
                            {false, ?T("没有出生点")}
                    end;
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("生成地图失败")}
            end;
        %%不是第一次进入 但需要刷新事件
        {update_event, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime} ->
            %%刷新事件
            {NewRole = #role{m_holiday_nian = UpdateHolidayNian}, _PushList} =
                update_tile(Role, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime),
            SaveHour = ?holiday_nian_power_time,
            SaveTime = SaveHour * ?hour_s,
            %%记录进入地图时的战力
            UpdateHolidayNian1 =
                case Now >= UnixTime + SaveTime of
                    true ->
                        UpdateHolidayNian#m_holiday_nian{power = MaxPower, power_unixtime = Now};
                    _ ->
                        UpdateHolidayNian
                end,
            %%刷新交互玩家数据
            PlaysSaveTime = ?other_players_time,
            NewHolidayNian =
                case Now >= PlayerUnixTime + PlaysSaveTime of
                    true ->
                        Players = get_players(Role),
                        UpdateHolidayNian1#m_holiday_nian{player = Players, player_unixtime = Now};
                    _ ->
                        UpdateHolidayNian1
                end,

            NewRole1 = NewRole#role{m_holiday_nian = NewHolidayNian},
            push(NewRole1, 28201),
            NewRole2 = role_trigger:fire(#evt_enter_nian{}, NewRole1),
            NewRole3 =
            case var:get_var(NewRole2, day, ?var_day_holiday_nian_log, {?false, ?false}) of
                {?false, DayFirstEvent} ->
                    log:save(join, {NewRole2, ?LS("新年年兽"), ?LS("今日首次进入年兽地图")}),
                    var:set_var(NewRole2, day, ?var_day_holiday_nian_log, {?true, DayFirstEvent});
                _ ->
                    NewRole2
            end,
            {ok, NewRole3, ?false};
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("进入地图失败")}
    end.

%% @doc 移动进入指定格子
-spec moveto(#role{}, pos_integer()) -> ok | {false, binary()} | {ok, #role{}}.
moveto(#role{m_holiday_nian = #m_holiday_nian{now = 0}}, _) ->
    {false, ?T("无法操作")};
moveto(#role{m_holiday_nian = #m_holiday_nian{now = Now}}, Now) ->
    {false, ?T("你已在这个格子")};
moveto(Role = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{tile_list = TileList, now = Now, camp_id = CampId}}, ToIndex) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            case holiday_nian_tile:check_moveto(Now, ToIndex) of
                true ->
                    case lists:keyfind(ToIndex, #nian_tile.index, TileList) of
                        #nian_tile{is_walk = ?holiday_nian_tile_block} ->
                            {false, ?T("目标格子不能进入")};
                        #nian_tile{evtid = EvtId} ->
                            case holiday_nian_data:get_event_walk(EvtId) of
                                ?true ->
                                    NewHolidayNian = HolidayNian#m_holiday_nian{now = ToIndex},
                                    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
                                    {ok, NewRole};
                                _ ->
                                    {false, ?T("该格子不可行走")}
                            end;
                        _ ->
                            {false, ?T("目标格子不存在")}
                    end;
                _ ->
                    {false, ?T("格子非法进入")}
            end;
        _ ->
            {false, ?T("活动没开始")}
    end.

%% @doc 提交贡品
-spec commit_tribute(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_tribute(Role, Num) ->
    case check_commit_tribute([holiday, val], Role, #{num => Num}) of
        {ok, LossNum} ->
            LossId = ?holiday_nian_tribute_id,
            Loss = format:val_to_loss([{LossId, LossNum}], holiday_item),
            case role_gain:do(Role, Loss) of
                {ok, LossRole} ->
                    holiday_nian_mgr:info({commit_tribute, LossNum}),
                    log:log_gain(Loss, Role, LossRole, ?LS("年兽活动"), ?LS("年兽活动")),
                    {ok, LossRole};
                _ ->
                    {false, ?T("资产不足")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("提交失败")}
    end.

%% @doc 购买年兽挑战次数
-spec buy_monster_time(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
buy_monster_time(Role, Type = 1) ->
    case check_buy_monster([holiday, time], Role, Type) of
        ok ->
            Expend = ?holiday_nian_timer_monster_buy_price,
            Loss = format:val_to_loss(Expend, holiday_nian),
            case role_gain:do(Role, Loss) of
                {ok, LossRole = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{timer_monster_combat_time = {OldTime, OldBuyTime}}}} ->
                    NewHolidayNian = HolidayNian#m_holiday_nian{timer_monster_combat_time = {OldTime + 1, OldBuyTime + 1}},
                    NewRole = LossRole#role{m_holiday_nian = NewHolidayNian},
                    log:log_gain(Loss, Role, NewRole, ?LS("年兽活动"), ?LS("年兽活动购买限时年兽挑战次数")),
                    {ok, NewRole};
                _ ->
                    {false, ?T("资产不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end;
buy_monster_time(Role, Type) ->
    case check_buy_monster([holiday, time], Role, Type) of
        ok ->
            Expend = ?holiday_nian_gold_monster_buy_price,
            Loss = format:val_to_loss(Expend, holiday_nian),
            case role_gain:do(Role, Loss) of
                {ok, LossRole = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{gold_monster_combat_time = {OldTime, OldBuyTime}}}} ->
                    NewHolidayNian = HolidayNian#m_holiday_nian{gold_monster_combat_time = {OldTime + 1, OldBuyTime + 1}},
                    NewRole = LossRole#role{m_holiday_nian = NewHolidayNian},
                    log:log_gain(Loss, Role, NewRole, ?LS("年兽活动"), ?LS("年兽活动购买金色年兽挑战次数")),
                    {ok, NewRole};
                _ ->
                    {false, ?T("资产不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 集字兑换
-spec collection(#role{}, pos_integer(), pos_integer()) -> {ok, #role{}} | {false, string()}.
collection(Role, Id, Num) ->
    case check_collection([holiday, time, collection], Role, Id, Num, #{}) of
        {ok, Loss, Gain} ->
            NewLoss = format:val_to_loss(Loss, holiday_item),
            NewGain = format:val_to_gain(Gain, holiday_nian),
            CollectionList = NewLoss ++ NewGain,
            case role_gain:do_notice(Role, CollectionList) of
                {ok, CollectionRole = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{collection = Collection}}} ->
                    NewCollection =
                    case lists:keyfind(Id, 1, Collection) of
                        {Id, OldNum} ->
                            lists:keyreplace(Id, 1, Collection, {Id, OldNum + Num});
                        _ ->
                            [{Id, Num} | Collection]
                    end,
                    NewHolidayNian = HolidayNian#m_holiday_nian{collection = NewCollection},
                    NewRole = CollectionRole#role{m_holiday_nian = NewHolidayNian},
                    log:log_gain(CollectionList, Role, NewRole, ?LS("年兽活动"), ?LS("年兽活动集字兑换")),
                    push(NewRole, 28217),
                    {ok, NewRole};
                _ ->
                    {false, ?T("兑换失败")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("兑换失败")}
    end.

%% @doc 保存表情
-spec save_face(#role{}, list()) -> {ok, #role{}} | {false, string()}.
save_face(Role = #role{m_holiday_nian = HolidayNian}, List) ->
    case check_face(Role, List) of
        ok ->
            NewHolidayNian = HolidayNian#m_holiday_nian{face = List},
            NewRole = Role#role{m_holiday_nian = NewHolidayNian},
            push(NewRole, 28220),
            role_robot:sync_role(NewRole),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 燃放烟花
-spec fireworks(#role{}) -> {ok, #role{}} | {false, string()}.
fireworks(Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            FireId = ?firework_itemid,
            Loss = format:val_to_loss([{FireId, 1}], holiday_item),
            DropId = ?firework_reward_drop,
            RewardList =
                case drop_lib:common_drop(Role, DropId) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, Val} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            Gain = format:val_to_gain(RewardList, holiday_nian),
            GainLoss = Loss ++ Gain,
            case role_gain:do(Role, GainLoss) of
                {ok, NewRole} ->
                    log:log_gain(GainLoss, Role, NewRole, ?LS("年兽活动"), ?LS("年兽活动放烟花")),
                    NewRole1 = role_trigger:fire(#evt_nian_firework{}, NewRole),
                    {ok , NewRole1, RewardList};
                _ ->
                    {false, ?T("烟花不足")}
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检测购买限时年兽挑战次数
check_buy_monster([], _Role, _Type) ->
    ok;
check_buy_monster([holiday | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, Type) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            check_buy_monster(Rest, Role, Type);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_buy_monster([time | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{timer_monster_combat_time = {_, OldBuyTime}}}, Type = 1) ->
    BuyTimeLimit = ?holiday_nian_timer_monster_buy_time,
    case OldBuyTime < BuyTimeLimit of
        true ->
            check_buy_monster(Rest, Role, Type);
        _ ->
            {false, ?T("已达到购买次数上限")}
    end;
check_buy_monster([time | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{gold_monster_combat_time = {_, OldBuyTime}}}, Type) ->
    BuyTimeLimit = ?holiday_nian_gold_monster_buy_time,
    case OldBuyTime < BuyTimeLimit of
        true ->
            check_buy_monster(Rest, Role, Type);
        _ ->
            {false, ?T("已达到购买次数上限")}
    end;
check_buy_monster(_, _Role, _Type) ->
    {false, ?T("参数错误")}.

%%检测是否能刷新
check_update_event([], _) ->
    ok;
check_update_event([holiday | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            check_update_event(Rest, Role);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_update_event([first | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{tile_list = TileList}}) ->
    case TileList =:= [] of
        true ->
            {false, ?T("无需刷新")};
        _ ->
            check_update_event(Rest, Role)
    end;
check_update_event(_, _Role) ->
    {false, ?T("参数错误")}.

%%检测进入地图
check_enter_map([], _, #{update_time := UpdateTime, timer_event := TimerEvent, type := Type, red_packet_update_time := RedPacketUpdateTime,
    last_red_packet_num := LastRedPacketNum, timer_monster_time := TimerMonsterTime, timer_monster_end_unixtime := TimerMonsterEndUnixTime,
    gold_monster_end_unixtime := GoldMonsterEndUnixTime}) ->
    {Type, UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime};
check_enter_map([holiday | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, Args) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            check_enter_map(Rest, Role, Args);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_enter_map([update_time | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{tile_list = TileList}}, Args) ->
    case holiday_nian_mgr:get_holiday_nian_update_time() of
        {UpdateTime, TimerEventList, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime} ->
            %%没有进入过地图需要先刷新地图
            case TileList =:= [] of
                true ->
                    check_enter_map(Rest, Role, Args#{update_time => UpdateTime, timer_event => TimerEventList, type => first,
                        red_packet_update_time => RedPacketUpdateTime, last_red_packet_num => LastRedPacketNum, timer_monster_time => TimerMonsterTime,
                        timer_monster_end_unixtime => TimerMonsterEndUnixTime, gold_monster_end_unixtime => GoldMonsterEndUnixTime});
                _ ->
                    check_enter_map(Rest, Role, Args#{update_time => UpdateTime, timer_event => TimerEventList, type => update_event,
                        red_packet_update_time => RedPacketUpdateTime, last_red_packet_num => LastRedPacketNum, timer_monster_time => TimerMonsterTime,
                        timer_monster_end_unixtime => TimerMonsterEndUnixTime, gold_monster_end_unixtime => GoldMonsterEndUnixTime})
            end;
        _ ->
            {false, ?T("无法进入地图")}
    end;
check_enter_map(_, _Role, _Args) ->
    {false, ?T("参数错误")}.

%%得到可以刷新的时间点列表
get_update_list(RoleUpdateTime, UpdateTime) ->
    Length = length(?holiday_nian_update_time),
    case UpdateTime - RoleUpdateTime >= Length of
        %%玩家少刷了一天以上的事件 只给刷一天的事件
        true ->
            lists:seq(1, Length);
        _ ->
            case UpdateTime > RoleUpdateTime of
                %%正常刷事件
                true ->
                    LastTime = UpdateTime - RoleUpdateTime,
                    case RoleUpdateTime rem Length of
                        %%玩家刷新次数刚好是一天刷新次数的倍数
                        0 ->
                            lists:seq(1, LastTime);
                        Result ->
                            case Result + LastTime > Length of
                                %%玩家需要刷新的次数 不在同一天
                                true ->
                                    NextRoundTime = Result + LastTime - Length,
                                    lists:seq(1, NextRoundTime)  ++ lists:seq(Result + 1, Length);
                                %%玩家需要刷新的次数 在同一天
                                _ ->
                                    lists:seq(Result + 1, Result + LastTime)
                            end
                    end;
                _ ->
                    []
            end
    end.

%%得到每个类型事件的数量
get_type_num([], AllTypeNum) ->
    AllTypeNum;
get_type_num([#nian_tile{evtid = EventId} | Rest], AllTypeNum) ->
    NewAllTypeNum =
        case holiday_nian_data:get_event_type(EventId) of
            Type when is_integer(Type) ->
                case lists:keyfind(Type, 1, AllTypeNum) of
                    {_, OldNum} ->
                        lists:keyreplace(Type, 1, AllTypeNum, {Type, OldNum + 1});
                    _ ->
                        [{Type, 1} | AllTypeNum]
                end;
            _ ->
                AllTypeNum
        end,
    get_type_num(Rest, NewAllTypeNum).


%%第一次进入生成地图  不生成事件
create_map(Role = #role{m_holiday_nian = HolidayNian}) ->
    MapId = ?holiday_nian_map_id,
    case map_data:get(MapId) of
        #map_data{tile_res_list = ResList} ->
            case map_data_walkable:get(MapId) of
                WalkData when is_list(WalkData) ->
                    case map_data_tile_res:get(MapId) of
                        ResData when is_list(ResData) ->
                            TitleList = get_title_list(WalkData, ResData, ResList),
                            NewHolidayNian = HolidayNian#m_holiday_nian{tile_list = TitleList, map_id = MapId},
                            NewRole = Role#role{m_holiday_nian = NewHolidayNian},
                            NewRole;
                        _ ->
                            {false, ?T("没有该地图数据")}
                    end;
                _ ->
                    {false, ?T("没有该地图数据")}
            end;
        _ ->
            {false, ?T("没有该地图的数据")}
    end.

%%初始化该层格子信息
get_title_list(WalkData, ResData, ResList) ->
    Y = 1,
    TitleList = [],
    get_title_list1(WalkData, ResData, ResList, Y, TitleList).

%%遍历Y坐标
get_title_list1([], [], _, _, TitleList) ->
    TitleList;
get_title_list1([WalkY | WalkRest], [ResY | ResRest], ResList, Y, TitleList) ->
    X = 1,
    NewTitleList = get_title_list2(WalkY, ResY, ResList, Y, X, TitleList),
    get_title_list1(WalkRest, ResRest, ResList, Y + 1, NewTitleList);
get_title_list1(_, _, _, _, TitleList) ->
    TitleList.

%%遍历X坐标
get_title_list2([], [], _, _, _, TitleList) ->
    TitleList;
get_title_list2([?holiday_nian_walk_blank | WalkRest], [_ResType | ResRest], ResList, Y, X, TitleList) ->
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, TitleList);
get_title_list2([Res | WalkRest], [ResType | ResRest], ResList, Y, X, TitleList) when Res > 1 ->
    Index = holiday_nian_tile:tileIndex({X, Y}),
    Title =
        case maps_util:keyfind(ResList, id, ResType) of
            {ok, #{id := ResType, evtid := EvtGroupId, list := List}} ->
                ResId = util:rand_list(List),
                #nian_tile{index = Index, is_walk = ?holiday_nian_tile_walk, group_id = EvtGroupId, res_id = ResId};
            _ ->
                #nian_tile{index = Index, is_walk = ?holiday_nian_tile_walk, group_id = 0, res_id = 0}
        end,
    NewTitleList = [Title | TitleList],
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, NewTitleList);
get_title_list2([_ | WalkRest], [ResType | ResRest], ResList, Y, X, TitleList) ->
    Index = holiday_nian_tile:tileIndex({X, Y}),
    Title =
        case maps_util:keyfind(ResList, id, ResType) of
            {ok, #{id := ResType, evtid := EvtGroupId, list := List}} ->
                ResId = util:rand_list(List),
                #nian_tile{index = Index, is_walk = ?holiday_nian_tile_block, group_id = EvtGroupId, res_id = ResId};
            _ ->
                #nian_tile{index = Index, is_walk = ?holiday_nian_tile_block, group_id = 0, res_id = 0}
        end,
    NewTitleList = [Title | TitleList],
    get_title_list2(WalkRest, ResRest, ResList, Y, X + 1, NewTitleList);
get_title_list2(_, _, _, _, _, TitleList) ->
    TitleList.

%%提交贡品检查
check_commit_tribute([], _Role, _Args = #{loss_num := LossNum}) ->
    {ok, LossNum};
check_commit_tribute([holiday | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, Args) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            check_commit_tribute(Rest, Role, Args);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_commit_tribute([val | Rest], Role, Args = #{num := Num}) ->
    case holiday_nian_mgr:get_holiday_nian_val() of
        {Val, MaxVal} when Val >= MaxVal ->
            {false, ?T("进度值已满，不能提交")};
        {Val, MaxVal} when Val + Num > MaxVal ->
            check_commit_tribute(Rest, Role, Args#{loss_num => max(0, MaxVal - Val)});
        {_Val, _MaxVal} ->
            check_commit_tribute(Rest, Role, Args#{loss_num => Num});
        _ ->
            {false, ?T("活动没开始")}
    end;
check_commit_tribute(_, _Role, _Args) ->
    {false, ?T("参数错误")}.



%%刷新格子事件(包括常规事件刷新，限时事件刷新，红包事件清除） {常规事件刷新次数，当前正在刷的限时事件，红包事件刷新次数，全服剩余红包次数，限时年兽刷新次数，限时年兽过期时间戳，金色年兽过期事件戳}
update_tile(Role = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{update_time = RoleUpdateTime, tile_list = TileList,
    red_packet_update_time = RoleRedPacketUpdateTime, timer_monster_update_time = RoleTimerMonsterUpdateTime}},
    UpdateTime, TimerEvent, RedPacketUpdateTime, LastRedPacketNum, TimerMonsterTime, TimerMonsterEndUnixTime, GoldMonsterEndUnixTime) ->
    %%获得已有的每个事件类型的数量
    AllTypeNum = get_type_num(TileList, []),

    %%打乱格子
    ShuffleTileList = list_util:shuffle(TileList),

    %%先处理常规事件（判断依据是自身刷新次数和管理器的刷新次数是否相同）
    %%已处理的新格子列表  所有事件类型的数量  推送格子列表
    {UpdateTileList, UpdateAllTypeNum, UpdatePushList} = update_normal_tile(ShuffleTileList, AllTypeNum, RoleUpdateTime, UpdateTime, []),

    %%处理红包事件（判断依据是自身刷新次数和管理器的刷新次数是否相同 全服是否有剩余红包 是否在刷红包事件）
    %%已处理的新格子列表  所有事件类型的数量  推送格子列表
    {RedPacketTileList, RedPacketAllTypeNum, RedPacketPushList} = update_red_packet_tile(UpdateTileList, UpdateAllTypeNum, TimerEvent, RoleRedPacketUpdateTime, RedPacketUpdateTime, LastRedPacketNum, UpdatePushList),

    %%上报常规事件和红包事件日志
    log_update_event(RedPacketPushList, Role),

    %%处理限时年兽事件（判断依据是自身刷新次数和管理器的刷新次数是否相同 是否在刷限时年兽事件 是否过期）
    {TimerMonsterHolidayNian, TimerMonsterTileList, TimerMonsterAllTypeNum, TimerMonsterPushList} =
    %%玩家年结构  格子列表 所有事件类型的数量 现在刷的限时事件 玩家限时年兽刷新次数 管理器限时年兽刷新的次数 管理器限时年兽过期时间戳  推送列表
        update_timer_monster_tile(HolidayNian, RedPacketTileList, RedPacketAllTypeNum, TimerEvent, RoleTimerMonsterUpdateTime, TimerMonsterTime, TimerMonsterEndUnixTime, RedPacketPushList),

    %%处理金色年兽事件（判断依据是是否在刷限时年兽事件 是否过期 是否刷过金色年兽事件）
    {GoldMonsterHolidayNian, GoldMonsterTileList, _GoldMonsterAllTypeNum, GoldMonsterPushList} = update_gold_monster_tile(TimerMonsterHolidayNian, TimerMonsterTileList, TimerMonsterAllTypeNum, TimerEvent, GoldMonsterEndUnixTime, TimerMonsterPushList),

    %%同步刷新次数
    NewHolidayNian = GoldMonsterHolidayNian#m_holiday_nian{tile_list = GoldMonsterTileList, update_time = UpdateTime, red_packet_update_time = RedPacketUpdateTime, timer_monster_update_time = TimerMonsterTime},
    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
    push(NewRole, 28223),
    {NewRole, GoldMonsterPushList}.

%%处理金色年兽事件
update_gold_monster_tile(HolidayNian = #m_holiday_nian{is_gold = IsGold}, TileList, AllTypeNum, TimerEvent, GoldMonsterEndUnixTime, PushList) ->
    Now = date:unixtime(),
    case lists:keyfind(?holiday_nian_event_gold_monster, 1, AllTypeNum) of
        %%玩家有金色年兽事件
        {?holiday_nian_event_gold_monster, _} ->
            case Now >= GoldMonsterEndUnixTime of
                %%已过期 让年兽沉睡
                true ->
                    NewAllTypeNum = lists:keydelete(?holiday_nian_event_gold_monster, 1, AllTypeNum),
                    %%让年兽沉睡
                    {NewTileList, NewAllTypeNum1, NewPushList} = sleep_gold_monster_tile(TileList, NewAllTypeNum, [], PushList),
                    {HolidayNian, NewTileList, NewAllTypeNum1, NewPushList};
                _ ->
                    {HolidayNian, TileList, AllTypeNum, PushList}
            end;
        %%玩家没有金色年兽事件
        _ ->
            case lists:member(?holiday_nian_gold_monster_group_id, TimerEvent) of
                %%在刷金色年兽 且没有过期 玩家没有刷过
                true when Now < GoldMonsterEndUnixTime, IsGold =:= ?false ->
                    NewAllTypeNum = lists:keydelete(?holiday_nian_event_gold_monster_sleep, 1, AllTypeNum),
                    %%让年兽苏醒
                    {NewTileList, NewAllTypeNum1, NewPushList} = wake_up_gold_monster_tile(TileList, NewAllTypeNum, [], PushList),
                    NewHolidayNian = HolidayNian#m_holiday_nian{is_gold = ?true},
                    {NewHolidayNian, NewTileList, NewAllTypeNum1, NewPushList};
                _ ->
                    {HolidayNian, TileList, AllTypeNum, PushList}
            end
    end.

%%处理限时年兽事件
update_timer_monster_tile(HolidayNian, TileList, AllTypeNum, TimerEvent, RoleTimerMonsterUpdateTime, TimerMonsterTime, TimerMonsterEndUnxitime, PushList) ->
    Now = date:unixtime(),
    case lists:keyfind(?holiday_nian_event_timer_monster, 1, AllTypeNum) of
        %%限时年兽在苏醒状态
        {?holiday_nian_event_timer_monster, _} ->
            case Now >= TimerMonsterEndUnxitime of
                %%限时年兽已超时 沉睡
                true ->
                    NewAllTypeNum = lists:keydelete(?holiday_nian_event_timer_monster, 1, AllTypeNum),
                    %%让年兽沉睡
                    {NewTileList, NewAllTypeNum1, NewPushList} = sleep_timer_monster_tile(TileList, NewAllTypeNum, [], PushList),
                    {HolidayNian, NewTileList, NewAllTypeNum1, NewPushList};
                _ ->
                    case lists:member(?holiday_nian_timer_monster_group_id, TimerEvent) of
                        %%当前在刷年兽 并且玩家限时年兽刷新次数小于管理器次数 说明玩家在上次年兽苏醒的时候下线 需要重置次数
                        true when RoleTimerMonsterUpdateTime < TimerMonsterTime ->
                            %%让年兽苏醒
                            FreeTime = ?holiday_nian_timer_monster_free_time,
                            NewHolidayNian = HolidayNian#m_holiday_nian{timer_monster_combat_time = {FreeTime, 0}},
                            {NewHolidayNian, TileList, AllTypeNum, PushList};
                        _ ->
                            {HolidayNian, TileList, AllTypeNum, PushList}
                    end
            end;
        %%限时年兽在沉睡状态
        _ ->
            case Now >= TimerMonsterEndUnxitime of
                %%限时年兽已超时 不唤醒
                true ->
                    {HolidayNian, TileList, AllTypeNum, PushList};
                _ ->
                   %%防止策划配表错误 苏醒的时候做进一步验证
                    case lists:member(?holiday_nian_timer_monster_group_id, TimerEvent) of
                        true when RoleTimerMonsterUpdateTime < TimerMonsterTime ->
                            NewAllTypeNum = lists:keydelete(?holiday_nian_event_timer_monster_sleep, 1, AllTypeNum),
                            %%让年兽苏醒
                            {NewTileList, NewAllTypeNum1, NewPushList} = wake_up_timer_monster_tile(TileList, NewAllTypeNum, [], PushList),
                            FreeTime = ?holiday_nian_timer_monster_free_time,
                            NewHolidayNian = HolidayNian#m_holiday_nian{timer_monster_combat_time = {FreeTime, 0}},
                            {NewHolidayNian, NewTileList, NewAllTypeNum1, NewPushList};
                        _ ->
                            {HolidayNian, TileList, AllTypeNum, PushList}
                    end
            end
    end.

%%沉睡限时年兽
sleep_timer_monster_tile([], TypeNum, NewTileList, PushList) ->
    {NewTileList, TypeNum, PushList};
sleep_timer_monster_tile([NianTile = #nian_tile{evtid = Evtid, group_id = GroupId} | Rest], TypeNum, NewTileList, PushList)
    when GroupId =:= ?holiday_nian_timer_monster_group_id orelse GroupId =:= ?holiday_nian_timer_monster_group_id2 ->
    %%做进一步验证
    case holiday_nian_data:get_event_type(Evtid) of
        ?holiday_nian_event_timer_monster ->
            case holiday_nian_data:get_evt(Evtid) of
                #holiday_nian_evt_data{ext = [ExchangeId]} ->
                    case holiday_nian_data:get_event_type(ExchangeId) of
                        Type = ?holiday_nian_event_timer_monster_sleep ->
                            NewTypeNum =
                                case lists:keyfind(Type, 1, TypeNum) of
                                    {Type, OldNum} ->
                                        lists:keyreplace(Type, 1, TypeNum, {Type, OldNum + 1});
                                    _ ->
                                        [{Type, 1} | TypeNum]
                                end,
                            NewNianTile = NianTile#nian_tile{evtid = ExchangeId},
                            sleep_timer_monster_tile(Rest, NewTypeNum, [NewNianTile | NewTileList], [NewNianTile | PushList]);
                        _ ->
                            sleep_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
                    end;
                _ ->
                    sleep_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
            end;
        _ ->
            sleep_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
    end;
sleep_timer_monster_tile([NianTile = #nian_tile{} | Rest], TypeNum, NewTileList, PushList) ->
    sleep_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList);
sleep_timer_monster_tile(OldTileList, TypeNum, NewTileList, PushList) ->
    {OldTileList ++ NewTileList, TypeNum, PushList}.

%%沉睡金色年兽
sleep_gold_monster_tile([], TypeNum, NewTileList, PushList) ->
    {NewTileList, TypeNum, PushList};
sleep_gold_monster_tile([NianTile = #nian_tile{evtid = Evtid, group_id = GroupId} | Rest], TypeNum, NewTileList, PushList)
    when GroupId =:= ?holiday_nian_gold_monster_group_id orelse GroupId =:= ?holiday_nian_gold_monster_group_id2 ->
    %%做进一步验证
    case holiday_nian_data:get_event_type(Evtid) of
        ?holiday_nian_event_gold_monster ->
            case holiday_nian_data:get_evt(Evtid) of
                #holiday_nian_evt_data{ext = [ExchangeId]} ->
                    case holiday_nian_data:get_event_type(ExchangeId) of
                        Type = ?holiday_nian_event_gold_monster_sleep ->
                            NewTypeNum =
                                case lists:keyfind(Type, 1, TypeNum) of
                                    {Type, OldNum} ->
                                        lists:keyreplace(Type, 1, TypeNum, {Type, OldNum + 1});
                                    _ ->
                                        [{Type, 1} | TypeNum]
                                end,
                            NewNianTile = NianTile#nian_tile{evtid = ExchangeId},
                            sleep_gold_monster_tile(Rest, NewTypeNum, [NewNianTile | NewTileList], [NewNianTile | PushList]);
                        _ ->
                            sleep_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
                    end;
                _ ->
                    sleep_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
            end;
        _ ->
            sleep_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
    end;
sleep_gold_monster_tile([NianTile = #nian_tile{} | Rest], TypeNum, NewTileList, PushList) ->
    sleep_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList);
sleep_gold_monster_tile(OldTileList, TypeNum, NewTileList, PushList) ->
    {OldTileList ++ NewTileList, TypeNum, PushList}.

%%唤醒限时年兽
wake_up_timer_monster_tile([], TypeNum, NewTileList, PushList) ->
    {NewTileList, TypeNum, PushList};
wake_up_timer_monster_tile([NianTile = #nian_tile{evtid = Evtid, group_id = GroupId} | Rest], TypeNum, NewTileList, PushList)
    when GroupId =:= ?holiday_nian_timer_monster_group_id orelse GroupId =:= ?holiday_nian_timer_monster_group_id2 ->
    case holiday_nian_data:get_event_type(Evtid) of
        ?holiday_nian_event_timer_monster_sleep ->
            case holiday_nian_data:get_evt(Evtid) of
                #holiday_nian_evt_data{ext = [ExchangeId]} ->
                    case holiday_nian_data:get_event_type(ExchangeId) of
                        Type = ?holiday_nian_event_timer_monster ->
                            NewTypeNum =
                                case lists:keyfind(Type, 1, TypeNum) of
                                    {Type, OldNum} ->
                                        lists:keyreplace(Type, 1, TypeNum, {Type, OldNum + 1});
                                    _ ->
                                        [{Type, 1} | TypeNum]
                                end,
                            NewNianTile = NianTile#nian_tile{evtid = ExchangeId, ext = []},
                            wake_up_timer_monster_tile(Rest, NewTypeNum, [NewNianTile | NewTileList], [NewNianTile | PushList]);
                        _ ->
                            wake_up_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
                    end;
                _ ->
                    wake_up_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
            end;
        _ ->
            wake_up_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
    end;
wake_up_timer_monster_tile([NianTile = #nian_tile{} | Rest], TypeNum, NewTileList, PushList) ->
    wake_up_timer_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList);
wake_up_timer_monster_tile(OldTileList, TypeNum, NewTileList, PushList) ->
    {OldTileList ++ NewTileList, TypeNum, PushList}.

%%唤醒金色年兽
wake_up_gold_monster_tile([], TypeNum, NewTileList, PushList) ->
    {NewTileList, TypeNum, PushList};
wake_up_gold_monster_tile([NianTile = #nian_tile{evtid = Evtid, group_id = GroupId} | Rest], TypeNum, NewTileList, PushList)
    when GroupId =:= ?holiday_nian_gold_monster_group_id orelse GroupId =:= ?holiday_nian_gold_monster_group_id2 ->
    case holiday_nian_data:get_event_type(Evtid) of
        ?holiday_nian_event_gold_monster_sleep ->
            case holiday_nian_data:get_evt(Evtid) of
                #holiday_nian_evt_data{ext = [ExchangeId]} ->
                    case holiday_nian_data:get_event_type(ExchangeId) of
                        Type = ?holiday_nian_event_gold_monster ->
                            NewTypeNum =
                                case lists:keyfind(Type, 1, TypeNum) of
                                    {Type, OldNum} ->
                                        lists:keyreplace(Type, 1, TypeNum, {Type, OldNum + 1});
                                    _ ->
                                        [{Type, 1} | TypeNum]
                                end,
                            NewNianTile = NianTile#nian_tile{evtid = ExchangeId},
                            wake_up_gold_monster_tile(Rest, NewTypeNum, [NewNianTile | NewTileList], [NewNianTile | PushList]);
                        _ ->
                            wake_up_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
                    end;
                _ ->
                    wake_up_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
            end;
        _ ->
            wake_up_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList)
    end;
wake_up_gold_monster_tile([NianTile = #nian_tile{} | Rest], TypeNum, NewTileList, PushList) ->
    wake_up_gold_monster_tile(Rest, TypeNum, [NianTile | NewTileList], PushList);
wake_up_gold_monster_tile(OldTileList, TypeNum, NewTileList, PushList) ->
    {OldTileList ++ NewTileList, TypeNum, PushList}.

%%处理红包事件
update_red_packet_tile(UpdateTileList, UpdateAllTypeNum, TimerEvent, RoleRedPacketUpdateTime, RedPacketUpdateTime, LastRedPacketNum, PushList) ->
    case lists:keyfind(?holiday_nian_event_red_packet, 1, UpdateAllTypeNum) of
        %%事件里有红包事件 全服还剩余有红包
        {?holiday_nian_event_red_packet, _} when LastRedPacketNum > 0 ->
            case lists:member(?holiday_nian_red_packet_gruop_id, TimerEvent) of
                %%需要刷新红包事件  红包刷新次数不相同 刷新红包
                true when RoleRedPacketUpdateTime < RedPacketUpdateTime ->
                    %%刷新前需清除上一轮红包
                    {DeleteRedPacketTile, DeletePushList} = delete_red_packet_tile(UpdateTileList, [], PushList),
                    NewAllTypeNum = lists:keydelete(?holiday_nian_event_red_packet, 1, UpdateAllTypeNum),
                    {NewPackTile, NewAllTypeNum1, RedPacketPushList} = do_update_red_packet_tile(DeleteRedPacketTile, [?holiday_nian_red_packet_gruop_id], NewAllTypeNum, [], DeletePushList),
                    {NewPackTile, NewAllTypeNum1, RedPacketPushList};
                %%需要刷新红包事件 刷新次数相同 不做处理
                true ->
                    {UpdateTileList, UpdateAllTypeNum, PushList};
                %%不需要刷新红包事件
                _ ->
                    {UpdateTileList, UpdateAllTypeNum, PushList}
            end;
        %% 事件里有红包事件 但全服已没有红包需要将红包事件去掉
        {?holiday_nian_event_red_packet, _} ->
            {DeleteRedPacketTile, DeletePushList} = delete_red_packet_tile(UpdateTileList, [], PushList),
            NewAllTypeNum = lists:keydelete(?holiday_nian_event_red_packet, 1, UpdateAllTypeNum),
            {DeleteRedPacketTile, NewAllTypeNum, DeletePushList};
        %%事件里没有红包事件  全服还剩余有红包
        _ when LastRedPacketNum > 0 ->
            case lists:member(?holiday_nian_red_packet_gruop_id, TimerEvent) of
                %%需要刷新红包事件 红包刷新次数不相同 刷新红包
                true when RoleRedPacketUpdateTime < RedPacketUpdateTime ->
                    {NewPackTile, NewAllTypeNum, RedPacketPushList} = do_update_red_packet_tile(UpdateTileList, [?holiday_nian_red_packet_gruop_id], UpdateAllTypeNum, [], PushList),
                    {NewPackTile, NewAllTypeNum, RedPacketPushList};
                %%需要刷新红包事件 红包刷新次数相同 不做处理
                true ->
                    {UpdateTileList, UpdateAllTypeNum, PushList};
                %%不需要刷新红包事件
                _ ->
                    {UpdateTileList, UpdateAllTypeNum, PushList}
            end;
        %%事件里没有红包事件  全服没有剩余红包
        _ ->
            {UpdateTileList, UpdateAllTypeNum, PushList}
    end.


%%处理常规事件
update_normal_tile(TileList, AllTypeNum, RoleUpdateTime, UpdateTime, PushList) ->
    case get_update_list(RoleUpdateTime, UpdateTime) of
        [] ->
            {TileList, AllTypeNum, PushList};
        UpdateList ->
            AllEventsDataList = holiday_nian_data:get_all_event_group(),
            UpdateEventList = [{GroupId, Events} || {GroupId, Events, ?holiday_nian_update_type_normal, UpdateTimeList} <- AllEventsDataList, length(UpdateTimeList -- UpdateList) < length(UpdateTimeList)],
            {UpdateTileList, UpdateAllTypeNum, NewPushList} = do_update_tile(TileList, UpdateEventList, [], AllTypeNum, PushList),
            {UpdateTileList, UpdateAllTypeNum, NewPushList}
    end.


%%刷新红包事件
do_update_red_packet_tile([], _TimerEvents, TypeNum, NewTileList, PushList) ->
    {NewTileList, TypeNum, PushList};
do_update_red_packet_tile([NianTile = #nian_tile{evtid = 0, group_id = GroupId, index = Index} | Rest], TimerEvents, TypeNum, NewTileList, PushList) ->
    case lists:member(GroupId, TimerEvents) of
        true ->
            {EventId, NewTypeNum} = get_red_packet_event_id(GroupId, TypeNum),
            NewNianTile = NianTile#nian_tile{evtid = EventId},
            NewPushList =
                case lists:keyfind(Index, #nian_tile.index, PushList) of
                    #nian_tile{} ->
                        lists:keyreplace(Index, #nian_tile.index, PushList, NewNianTile);
                    _ ->
                        [NewNianTile | PushList]
                end,
            do_update_red_packet_tile(Rest, TimerEvents, NewTypeNum, [NewNianTile | NewTileList], NewPushList);
        _ ->
            do_update_red_packet_tile(Rest, TimerEvents, TypeNum, [NianTile | NewTileList], PushList)
    end;
do_update_red_packet_tile([NianTile = #nian_tile{} | Rest], TimerEvents, TypeNum, NewTileList, PushList) ->
    do_update_red_packet_tile(Rest, TimerEvents, TypeNum, [NianTile | NewTileList], PushList);
do_update_red_packet_tile(OldTileList, _TimerEvents, TypeNum, NewTileList, PushList) ->
    {OldTileList ++ NewTileList, TypeNum, PushList}.

%%获得红包的事件id
get_red_packet_event_id(GroupId, TypeNum) ->
    case holiday_nian_data:get_event_id(GroupId) of
        EventList when is_list(EventList) ->
            {EventId, NewTypeNum} = get_timer_event_id1(EventList, 1, TypeNum),
            {EventId, NewTypeNum};
        _ ->
            {0, TypeNum}
    end.

%%获得限时事件的事件id
get_timer_event_id1(_EventList, 0, TypeNum) ->
    {0, TypeNum};
get_timer_event_id1(EventList, UpdateTime, TypeNum) ->
    case util:rand_list(EventList, 2) of
        {0, _} ->
            get_timer_event_id1(EventList, max(0, UpdateTime - 1), TypeNum);
        {EventId, _} ->
            case holiday_nian_data:get_event_type(EventId) of
                Type when is_integer(Type) ->
                    case holiday_nian_data:get_event_limit(Type) of
                        LimitNum when is_integer(LimitNum) ->
                            case lists:keyfind(Type, 1, TypeNum) of
                                {Type, OldNum} when OldNum >= LimitNum ->
                                    {0, TypeNum};
                                {Type, OldNum} ->
                                    NewTypeNum = lists:keyreplace(Type, 1, TypeNum, {Type, OldNum + 1}),
                                    {EventId, NewTypeNum};
                                _ ->
                                    {EventId, [{Type, 1} | TypeNum]}
                            end;
                        _ ->
                            {EventId, TypeNum}
                    end;
                _ ->
                    {0, TypeNum}
            end;
        _ ->
            {0, TypeNum}
    end.

%%执行刷新操作
do_update_tile(TileList, [], _OldTileList, AllTypeNum, PushList) ->
    {TileList, AllTypeNum, PushList};
do_update_tile([], _, OldTileList, AllTypeNum, PushList) ->
    {OldTileList, AllTypeNum, PushList};
do_update_tile([Tile = #nian_tile{evtid = 0, group_id = GroupId} | Rest], UpdateEventList, OldTileList, AllTypeNum, PushList) ->
    case lists:keyfind(GroupId, 1, UpdateEventList) of
        {_, EventList} ->
            case get_event_id(EventList, AllTypeNum) of
                {EventId, NewAllTypeNum} ->
                    NewTile = Tile#nian_tile{evtid = EventId},
                    do_update_tile(Rest, UpdateEventList, [NewTile | OldTileList], NewAllTypeNum, [NewTile | PushList]);
                {EventId, born, NewAllTypeNum} ->
                    NewTile = Tile#nian_tile{evtid = EventId, is_born = ?true},
                    do_update_tile(Rest, UpdateEventList, [NewTile | OldTileList], NewAllTypeNum, [NewTile | PushList]);
                _ ->
                    do_update_tile(Rest, UpdateEventList, [Tile | OldTileList], AllTypeNum, PushList)
            end;
        _ ->
            do_update_tile(Rest, UpdateEventList, [Tile | OldTileList], AllTypeNum, PushList)
    end;
do_update_tile([Tile = #nian_tile{} | Rest], UpdateEventList, OldTileList, AllTypeNum, PushList) ->
    do_update_tile(Rest, UpdateEventList, [Tile | OldTileList], AllTypeNum, PushList);
do_update_tile(TileList, _, OldTileList, AllTypeNum, PushList) ->
    {TileList ++ OldTileList, AllTypeNum, PushList}.

%%获得刷新时格子的事件id
get_event_id(EventList, AllTypeNum) ->
    case util:rand_list(EventList, 2) of
        {EventId, _} ->
            case holiday_nian_data:get_event_type(EventId) of
                Type when Type =:= ?holiday_nian_event_born ->
                    case holiday_nian_data:get_event_limit(Type) of
                        LimitNum when is_integer(LimitNum) ->
                            case lists:keyfind(Type, 1, AllTypeNum) of
                                {_Type, OldNum} when OldNum >= LimitNum ->
                                    false;
                                {_Type, OldNum} ->
                                    NewAllTypeNum = lists:keyreplace(Type, 1, AllTypeNum, {Type, OldNum + 1}),
                                    {EventId, born, NewAllTypeNum};
                                _ ->
                                    {EventId, born, [{Type, 1} | AllTypeNum]}
                            end;
                        _ ->
                            {EventId, born, AllTypeNum}
                    end;
                Type when is_integer(Type) ->
                    case holiday_nian_data:get_event_limit(Type) of
                        LimitNum when is_integer(LimitNum) ->
                            case lists:keyfind(Type, 1, AllTypeNum) of
                                {_, OldNum} when OldNum >= LimitNum ->
                                    false;
                                {_Type, OldNum} ->
                                    NewAllTypeNum = lists:keyreplace(Type, 1, AllTypeNum, {Type, OldNum + 1}),
                                    {EventId, NewAllTypeNum};
                                _ ->
                                    {EventId, [{Type, 1} | AllTypeNum]}
                            end;
                        _ ->
                            {EventId, AllTypeNum}
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%删除红包事件
delete_red_packet_tile([], TileList, PushList) ->
    {TileList, PushList};
delete_red_packet_tile([NianTile = #nian_tile{group_id = ?holiday_nian_red_packet_gruop_id, evtid = EvtId} | Rest], TileList, PushList) when EvtId > 0 ->
    NewNianTile = NianTile#nian_tile{evtid = 0},
    delete_red_packet_tile(Rest, [NewNianTile | TileList], [NewNianTile | PushList]);
delete_red_packet_tile([NianTile = #nian_tile{} | Rest], TileList, PushList) ->
    delete_red_packet_tile(Rest, [NianTile | TileList], PushList);
delete_red_packet_tile(OldTileList, TileList, PushList) ->
    {OldTileList ++ TileList, PushList}.

%%检查兑换条件
check_collection([], _Role, _Id, _Num, #{loss := Loss, gain := Gain}) ->
    {ok, Loss, Gain};
check_collection([holiday | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, Id, Num, Args) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            check_collection(Rest, Role, Id, Num, Args);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_collection([time | Rest], Role = #role{m_holiday_nian = #m_holiday_nian{collection = Collection}}, Id, Num, Args) ->
    Now = date:unixtime(),
    case holiday_nian_data:get_collection_time(Id) of
        {LimitTime, StartUnixTime, EndUnixTime} when Now >= StartUnixTime, Now =< EndUnixTime ->
            case lists:keyfind(Id, 1, Collection) of
                {Id, OldNum} when OldNum + Num =< LimitTime ->
                    check_collection(Rest, Role, Id, Num, Args);
                {Id, _OldNum} ->
                    {false, ?T("超过兑换上限")};
                _ when Num =< LimitTime ->
                    check_collection(Rest, Role, Id, Num, Args);
                _ ->
                    {false, ?T("超过兑换上限")}
            end;
        {_LimitTime, _StartUnixTime, _EndUnixTime} ->
            {false, ?T("不在兑换时间内")};
        _ ->
            {false, ?T("不能兑换")}
    end;
check_collection([collection | Rest], Role, Id, Num, Args) ->
    case holiday_nian_data:get_collection_loss_gain(Id) of
        {Loss, Gain} when is_list(Loss), is_list(Gain) ->
            NewLoss = [{LossBaseId, LossNum * Num} || {LossBaseId, LossNum} <- Loss],
            NewGain = [{GainBaseId, GainNum * Num} || {GainBaseId, GainNum} <- Gain],
            check_collection(Rest, Role, Id, Num, Args#{loss => NewLoss, gain => NewGain});
        _ ->
            {false, ?T("活动没开始")}
    end;
check_collection(_, _Role, _Id, _Num, _Args) ->
    {false, ?T("参数错误")}.

%%转换客户端集字兑换数据
push_collection(_Now, [], _Collection, PushList) ->
    PushList;
push_collection(Now, [{Id, MaxNum} | Rest], Collection, PushList) ->
    {Flag, StartUnixTime1, EndUnixTime1} =
    case holiday_nian_data:get_collection_time(Id) of
        {_, StartUnixTime, EndUnixTime} when Now >= StartUnixTime, Now =< EndUnixTime ->
            {?true, StartUnixTime, EndUnixTime};
        {_, StartUnixTime, EndUnixTime} ->
            {?false, StartUnixTime, EndUnixTime};
        _ ->
            {?false, 0, 0}
    end,
    case lists:keyfind(Id, 1, Collection) of
        {Id, Num} ->
            push_collection(Now, Rest, Collection, [{Id, max(0, MaxNum - Num), Flag, StartUnixTime1, EndUnixTime1} | PushList]);
        _ ->
            push_collection(Now, Rest, Collection, [{Id, MaxNum, Flag, StartUnixTime1, EndUnixTime1} | PushList])
    end;
push_collection(_Now, _, _Collection, PushList) ->
    PushList.

%%检查表情保存
check_face(Role = #role{m_holiday_nian = #m_holiday_nian{camp_id = CampId}}, List) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            NewList = [{Pos, Id} || {Pos, Id} <- List, Pos >= 1, Pos =< 3],
            case length(NewList) =:= length(List) of
                true ->
                    ok;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("活动还没开始")}
    end.

%%获得交互玩家数据
get_players(#role{id = RoleId}) ->
    IdList = [Id || #role_online{id = Id} <- ets:tab2list(role_online), Id =/= RoleId],
    LimitNum = ?other_players_limit,
    ShuffleIdList = list_util:shuffle(IdList),
    Players = do_get_players(ShuffleIdList, LimitNum, []),
    Players.

%%获得交互玩家数据
do_get_players(_IdList, LimitNum, NewPlayers) when LimitNum < 1 ->
    NewPlayers;
do_get_players([], _LimitNum, NewPlayers) ->
    NewPlayers;
do_get_players([Id | Rest], LimitNum, NewPlayers) ->
    case role_robot:lookup(Id) of
        {ok, #role_robot{name = Name, honor = HonorId, holiday_nian_face = Face}} ->
            NewLookId =
                case home_lib:lookup(Id) of
                    {ok, #home{look_id = LookId}} ->
                        LookId;
                    _ ->
                        1
                end,
            NewFace =
                case Face of
                    [] ->
                        ?holiday_nian_default_face;
                    _ ->
                        Face
                end,
            Player = #player{r_id = Id, name = Name, look_id = NewLookId, honor_id = HonorId, face = NewFace},
            do_get_players(Rest, LimitNum - 1, [Player | NewPlayers]);
        _ ->
            do_get_players(Rest, LimitNum, NewPlayers)
    end;
do_get_players(_IdList, _LimitNum, NewPlayers) ->
    NewPlayers.

%%上报日志.
log_update_event([], _Role) ->
    ok;
log_update_event([#nian_tile{evtid = 0} | Rest], Role) ->
    log_update_event(Rest, Role);
log_update_event([#nian_tile{evtid = EvtId} | Rest], Role) ->
    case holiday_nian_data:get_log_name(EvtId) of
        undefined ->
            log_update_event(Rest, Role);
        Name ->
            log:save(join, {Role, ?LS("新年年兽事件参与"), util:fbin(?LS("~ts事件-生成"), [Name])}),
            log_update_event(Rest, Role)
    end;
log_update_event(_, _Role) ->
    ok.
