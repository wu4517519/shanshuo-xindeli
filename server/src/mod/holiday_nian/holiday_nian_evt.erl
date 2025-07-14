%%----------------------------------------------------
%% 年兽事件操作点击
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_evt).
-export([
     click/4
    ,action/7
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_nian.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("item.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("game_assets.hrl").
-include("sprite.hrl").
-include("var.hrl").
-include("avatar.hrl").

%% @doc 年兽事件点击
-spec click(#role{}, Index::pos_integer(), Action::non_neg_integer(), Ext::list()) -> {false, binary()} | {ok, #role{}} | ok.
click(#role{m_holiday_nian = #m_holiday_nian{tile_list = []}}, _, _, _) ->
    {false, ?T("无法操作")};
click(Role = #role{m_holiday_nian = HolidayNian = #m_holiday_nian{tile_list = TileList, now = NowIndex, camp_id = CampId}}, Index, Action, Ext) ->
    case holiday_lib:get_open_holiday(Role, [?hd_7010_nian, ?hd_97010_nian, ?hd_997010_nian]) of
        #holiday{camp_id = CampId} ->
            case holiday_nian_tile:check_click(NowIndex, Index) of
                true ->
                    case lists:keyfind(Index, #nian_tile.index, TileList) of
                        false ->
                            {false, ?T("格子事件不存在")};
                        #nian_tile{evtid = 0}->
                            {false, ?T("无法操作空事件")};
                        NianTile = #nian_tile{evtid = EvtId} ->
                            case holiday_nian_data:get_evt(EvtId) of
                                #holiday_nian_evt_data{main_id = MainId} when MainId > 0 ->
                                    case lists:keyfind(MainId, #nian_tile.evtid, TileList) of
                                        false ->
                                            {false, ?T("格子事件不存在")};
                                        MainNianTile = #nian_tile{evtid = MainEvtId} ->
                                            do_click(Role, HolidayNian, MainNianTile, Action, Ext, holiday_nian_data:get_evt(MainEvtId));
                                        _ ->
                                            {false, ?T("格子状态异常")}
                                    end;
                                #holiday_nian_evt_data{} ->
                                    do_click(Role, HolidayNian, NianTile, Action, Ext, holiday_nian_data:get_evt(EvtId));
                                _ ->
                                    {false, ?T("格子状态异常")}
                            end;
                        _ ->
                            {false, ?T("格子状态异常")}
                    end;
                _ ->
                    {false, ?T("事件距离太远")}
            end;
        _ ->
            {false, ?T("不在活动期间内")}
    end.

%% @doc %%执行操作格子
-spec action(#role{}, #m_holiday_nian{}, #nian_tile{}, list(), #holiday_nian_evt_data{}, list(), tuple()) -> {ok, #role{}} | {false, string()}.
action(Role, HolidayNian = #m_holiday_nian{tile_list = TileList}, NianTile = #nian_tile{index = Index}, _, #holiday_nian_evt_data{id = EvtId, type = Type}, [], Args) ->
    NewTileList = lists:keyreplace(Index, #nian_tile.index, TileList, NianTile),
    NewHolidayNian = HolidayNian#m_holiday_nian{tile_list = NewTileList},
    NewRole = Role#role{m_holiday_nian = NewHolidayNian},
    holiday_nian:push(NewRole, 28218, {[NianTile]}),

    %%增加日志
    NewRole1 = log_action(NewRole, Args, EvtId, Type),

    case Type of
        ?holiday_nian_event_red_packet ->
            case  special_handle_red_packet(NewRole1, Args, EvtId) of
                {ok, RedNewRole} ->
                    holiday_nian:push(RedNewRole, 28223),
                    {ok, RedNewRole};
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            {ok, NewRole1}
    end;
%%执行操作格子 操作事件
action(Role, HolidayNian, NianTile, Ext, EvtData, [do | Rest], Args) ->
    case do_action(Role, HolidayNian, NianTile, Ext, EvtData, Args) of
        ok ->
            action(Role, HolidayNian, NianTile, Ext, EvtData, Rest, Args#{flag => ?true});
        {ok, NewRole, NewHolidayNian, NewNianTile, NewArgs} ->
            action(NewRole, NewHolidayNian, NewNianTile, Ext, EvtData, Rest, NewArgs);
        %%战斗事件就断开 不做后续处理
        {ok, NewRole, NewHolidayNian, NewNianTile, NewArgs, combat} ->
            action(NewRole, NewHolidayNian, NewNianTile, Ext, EvtData, [], NewArgs#{combat => ?true});
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("参数错误")}
    end;
%%执行操作格子 是否删除事件
action(Role, HolidayNian, NianTile = #nian_tile{evtid = EvtId}, Ext, EvtData = #holiday_nian_evt_data{type = Type}, [delete | Rest], Args = #{flag := Flag}) ->
    NewNianTile =
        case Type =:= ?holiday_nian_event_red_packet orelse (Flag =:= ?true andalso EvtId =/= 0) of
            %%红包事件或者事件触发成功则去除事件
            true ->
                NianTile#nian_tile{evtid = 0};
            _ ->
                NianTile
        end,
    action(Role, HolidayNian, NewNianTile, Ext, EvtData, Rest, Args);
%%执行操作格子 执行奖励
action(Role, HolidayNian, NianTile, Ext,
    EvtData = #holiday_nian_evt_data{win_reward_list = WinRewardList, type = Type}, [reward | Rest], Args = #{flag := Flag}) ->
    Return =
        case Flag of
            ?true ->
                reward(Role, HolidayNian, NianTile, WinRewardList, Type);
            _ ->
                {Role, HolidayNian, NianTile, []}
        end,
    case Return of
        {NewRole, NewHolidayNian, NewNianTile, RewardList} ->
            action(NewRole, NewHolidayNian, NewNianTile, Ext, EvtData, Rest, Args#{reward_list => RewardList});
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("获得奖励失败")}
    end;
action(_, _, _, _, _, _, _) ->
    {false, ?T("参数错误")}.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 事件点击处理 根据操作类型 和 配置信息匹配不同的事件作相应的操作处理
%%请求数据
do_click(Role, HolidayNian, NianTile, ?holiday_nian_action_lookup, Ext, EvtData) ->
    case observer(Role, HolidayNian, NianTile, Ext, EvtData) of
        ok ->
            {ok, Role};
        {ok, NewRole, NewHolidayNian = #m_holiday_nian{tile_list = TileList}, NewNianTile = #nian_tile{index = Index}} ->
            NewTileList = lists:keyreplace(Index, #nian_tile.index, TileList, NewNianTile),
            NewHolidayNian1 = NewHolidayNian#m_holiday_nian{tile_list = NewTileList},
            NewRole1 = NewRole#role{m_holiday_nian = NewHolidayNian1},
            {ok, NewRole1};
        {false, Reason} ->
            {false, Reason}
    end;
%%操作格子
do_click(Role, HolidayNian, NianTile, ?holiday_nian_action_do, Ext, EvtData) ->
    action(Role, HolidayNian, NianTile, Ext, EvtData, [do, delete, reward], #{});
do_click(_Role, _HolidayNian, _NianTile, _Action, _Ext, _EvtData) ->
    ?ERR("角色[~ts]操作格子:~w 失败 action=~w ext=~w, evt_data=~w", [_Role#role.name, _NianTile, _Action, _Ext, _EvtData]),
    {false, ?T("操作失败")}.

%%执行操作观察事件
%%空事件
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_dun_event_blank}) ->
    ok;
%%小年兽
observer(Role, HolidayNian = #m_holiday_nian{power = MaxPower}, NianTile = #nian_tile{ext = RoleExt}, _Ext,
    #holiday_nian_evt_data{type = ?holiday_nian_event_monster, ext = DataExt}) ->
    case RoleExt of
        %%查看小年兽阵容
        [{UnitId, Lev, AllPower}] ->
            holiday_nian:push(Role, 28210, {UnitId, Lev, AllPower}),
            ok;
        %%获得小年兽阵容
        _ ->
            case holiday_nian_data:get_small_monster_lev(MaxPower) of
                Lev when is_integer(Lev) ->
                    case DataExt of
                        [UnitId] ->
                            AllPower =
                            case unit_monster:gen_fight_objects(Lev, UnitId) of
                                [] ->
                                    0;
                                [DefendList | _] ->
                                    get_power(DefendList, 0);
                                _ ->
                                    0
                            end,
                            holiday_nian:push(Role, 28210, {UnitId, Lev, AllPower}),
                            NewNianTile = NianTile#nian_tile{ext = [{UnitId, Lev, AllPower}]},
                            {ok, Role, HolidayNian, NewNianTile};
                        _ ->
                            {false, ?T("没有年兽单位")}
                    end;
                _ ->
                    {false, ?T("没有年兽等级")}
            end
    end;
%%出生点
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_born}) ->
    ok;
%%告示牌
observer(Role, _HolidayNian, _NianTile = #nian_tile{index = Index}, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_billboard, ext = BillBoardId}) ->
    case BillBoardId of
        [Id | _] ->
            holiday_nian:push(Role, 28205, {Index, [{?holiday_nian_proto28205_1, Id, 0}]}),
            ok;
        _ ->
            ok
    end;
%%获得物品
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain}) ->
    ok;
%%npc对话
observer(Role, HolidayNian, NianTile = #nian_tile{index = Index, ext = RoleExt}, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_npc, ext = QuestionList}) ->
    case RoleExt of
        [] ->
            case util:rand_list(QuestionList, 2) of
                {QuestionId, _} ->
                    NewNianTile = NianTile#nian_tile{ext = [QuestionId]},
                    holiday_nian:push(Role, 28205, {Index, [{?holiday_nian_proto28205_2, QuestionId, 0}]}),
                    {ok, Role, HolidayNian, NewNianTile};
                _ ->
                    {false, ?T("没有题目")}
            end;
        [QuestionId | _] ->
            holiday_nian:push(Role, 28205, {Index, [{?holiday_nian_proto28205_2, QuestionId, 0}]}),
            ok;
        _ ->
            {false, ?T("没有题目")}
    end;
%%可破坏障碍
observer(Role, _HolidayNian, _NianTile = #nian_tile{index = Index}, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_barrier, ext = IdList}) ->
    PushList = [{?holiday_nian_proto28205_3, BaseId, Num} ||{BaseId, Num} <- IdList],
    holiday_nian:push(Role, 28205, {Index, PushList}),
    ok;
%%不可破坏障碍
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_forever_barrier}) ->
    ok;
%%获得字
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_character}) ->
    ok;
%%获得贡品
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_tribute}) ->
    ok;
%%获得烟花
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_fireworks}) ->
    ok;
%%红包
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_red_packet}) ->
    ok;
%%限时年兽
observer(Role, HolidayNian = #m_holiday_nian{timer_monster_combat_time = {LastTime, BuyTime}}, NianTile = #nian_tile{ext = TileExt, index = Index}, _Ext, #holiday_nian_evt_data{type = Type = ?holiday_nian_event_timer_monster}) ->
    Now = date:unixtime(),
    case TileExt of
        %%获得年兽Id
        [] ->
            case holiday_nian_mgr:get_holiday_nian_timer_monster() of
                {Time, EndUnixTime} when EndUnixTime > Now ->
                    case holiday_nian_data:get_monster_id({Time, Type}) of
                        BaseId when is_integer(BaseId) ->
                            LastBuyTime = ?holiday_nian_timer_monster_buy_time,
                            NewLastBuyTime = max(0, LastBuyTime - BuyTime),
                            LastUnixTime = max(0, EndUnixTime - Now),
                            holiday_nian:push(Role, 28215, {Type, BaseId, LastTime, NewLastBuyTime, LastUnixTime, Index}),
                            NewNianTile = NianTile#nian_tile{ext = [BaseId]},
                            {ok, Role, HolidayNian, NewNianTile};
                        _ ->
                            {false, ?T("没有年兽可挑战")}
                    end;
                _ ->
                    {false, ?T("年兽已消失")}
            end;
        %%查看年兽id
        [UnitId] ->
            case holiday_nian_mgr:get_holiday_nian_timer_monster() of
                {_Time, EndUnixTime} when EndUnixTime > Now ->
                    LastBuyTime = ?holiday_nian_timer_monster_buy_time,
                    NewLastBuyTime = max(0, LastBuyTime - BuyTime),
                    LastUnixTime = max(0, EndUnixTime - Now),
                    holiday_nian:push(Role, 28215, {Type, UnitId, LastTime, NewLastBuyTime, LastUnixTime, Index}),
                    ok;
                _ ->
                    {false, ?T("年兽已消失")}
            end
    end;
%%金色年兽
observer(Role, HolidayNian = #m_holiday_nian{gold_monster_combat_time = {LastTime, BuyTime}}, NianTile = #nian_tile{ext = TileExt, index = Index}, _Ext, #holiday_nian_evt_data{type = Type = ?holiday_nian_event_gold_monster}) ->
    Now = date:unixtime(),
    case TileExt of
        %%获得年兽id
        [] ->
            case holiday_nian_mgr:get_holiday_nian_gold_monster() of
                EndUnixTime when is_integer(EndUnixTime), EndUnixTime > Now ->
                    case holiday_nian_data:get_monster_id({1, Type}) of
                        BaseId when is_integer(BaseId) ->
                            LastBuyTime = ?holiday_nian_gold_monster_buy_time,
                            NewLastBuyTime = max(0, LastBuyTime - BuyTime),
                            LastUnixTime = max(0, EndUnixTime - Now),
                            holiday_nian:push(Role, 28215, {Type, BaseId, LastTime, NewLastBuyTime, LastUnixTime, Index}),
                            NewNianTile = NianTile#nian_tile{ext = [BaseId]},
                            {ok, Role, HolidayNian, NewNianTile};
                        _ ->
                            {false, ?T("没有年兽可挑战")}
                    end;
                _ ->
                    {false, ?T("年兽已消失")}
            end;
        %%查看年兽id
        [UnitId] ->
            case holiday_nian_mgr:get_holiday_nian_gold_monster() of
                EndUnixTime when is_integer(EndUnixTime), EndUnixTime > Now ->
                    LastBuyTime = ?holiday_nian_gold_monster_buy_time,
                    NewLastBuyTime = max(0, LastBuyTime - BuyTime),
                    LastUnixTime = max(0, EndUnixTime - Now),
                    holiday_nian:push(Role, 28215, {Type, UnitId, LastTime, NewLastBuyTime, LastUnixTime, Index}),
                    ok;
                _ ->
                    {false, ?T("年兽已消失")}
            end
    end;
%%限时年兽（不可挑战状态）
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_timer_monster_sleep}) ->
    ok;
%%金色年兽（不可挑战状态）
observer(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gold_monster_sleep}) ->
    ok;
observer(_, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%操作具体事件
%%空白事件
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_dun_event_blank}, _Args) ->
    ok;
%%小年兽事件
do_action(Role, HolidayNian, NianTile, Ext, EvtData = #holiday_nian_evt_data{type = ?holiday_nian_event_monster}, Args) ->
    case holiday_nian_evt_lib:combat(Role, HolidayNian, NianTile, Ext, EvtData, Args) of
        {ok, NewRole, NewHolidayNian, NewNianTile} ->
            {ok, NewRole, NewHolidayNian, NewNianTile, Args, combat};
        {false, Reason} ->
            {false, Reason}
    end;
%%出生点
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_born}, _Args) ->
    {false, ?T("该格子不可操作")};
%%告示牌
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_billboard}, _Args) ->
    {false, ?T("该格子不可操作")};
%%获得物品
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain}, _Args) ->
    ok;
%%npc
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_npc}, _Args) ->
    {false, ?T("该格子不可操作")};
%%可破坏障碍
do_action(Role, HolidayNian, NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_barrier, ext = LossList}, Args) ->
    case holiday_nian_bag:loss(HolidayNian, LossList) of
        {ok, NewHolidayNian} ->
            {ok, Role, NewHolidayNian, NianTile, Args#{flag => ?true}};
        {false, Reason} ->
            {false, Reason}
    end;
%%不可破坏障碍
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_forever_barrier}, _Args) ->
    {false, ?T("该格子不可操作")};
%%获得字
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_character}, _Args) ->
    ok;
%%获得贡品
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_tribute}, _Args) ->
    ok;
%%获得烟花
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gain_fireworks}, _Args) ->
    ok;
%%红包
do_action(Role, HolidayNian, NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_red_packet}, Args) ->
    RoleTodayNum = var:get_var(Role, day, ?var_day_holiday_nian_red_packet, 0),
    case holiday_nian_mgr:get_holiday_nian_last_red_packet() of
        {LastRedPacketNum, _RedPacketInformation} when LastRedPacketNum > 0 ->
            DayLimit = ?holiday_nian_red_packet_day_limit,
            case RoleTodayNum >= DayLimit of
                true ->
                    notice:alert(?T("今日不可再领取红包")),
                    {ok, Role, HolidayNian, NianTile, Args#{flag => ?false}};
                _ ->
                    {ok, Role, HolidayNian, NianTile, Args#{flag => ?true}}
            end;
        _ ->
            notice:alert(?T("红包数量不足，无法领取")),
            {ok, Role, HolidayNian, NianTile, Args#{flag => ?false}}
    end;
%%限时年兽
do_action(Role, HolidayNian = #m_holiday_nian{timer_monster_combat_time = {CanTime, _}}, NianTile, Ext, EvtData = #holiday_nian_evt_data{type = ?holiday_nian_event_timer_monster}, Args) ->
    Now = date:unixtime(),
    case holiday_nian_mgr:get_holiday_nian_timer_monster() of
        {_Time, EndUnixTime} when EndUnixTime > Now ->
            case CanTime > 0 of
                true ->
                    case holiday_nian_evt_lib:combat(Role, HolidayNian, NianTile, Ext, EvtData, Args) of
                        {ok, NewRole, NewHolidayNian, NewNianTile} ->
                            {ok, NewRole, NewHolidayNian, NewNianTile, Args, combat};
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("没有挑战次数")}
            end;
        _ ->
            {false, ?T("年兽已休眠")}
    end;
%%金色年兽
do_action(Role, HolidayNian = #m_holiday_nian{gold_monster_combat_time = {CanTime, _}}, NianTile, Ext, EvtData = #holiday_nian_evt_data{type = ?holiday_nian_event_gold_monster}, Args) ->
    Now = date:unixtime(),
    case holiday_nian_mgr:get_holiday_nian_gold_monster() of
        EndUnixTime when is_integer(EndUnixTime), EndUnixTime > Now ->
            case CanTime > 0 of
                true ->
                    case holiday_nian_evt_lib:combat(Role, HolidayNian, NianTile, Ext, EvtData, Args) of
                        {ok, NewRole, NewHolidayNian, NewNianTile} ->
                            {ok, NewRole, NewHolidayNian, NewNianTile, Args, combat};
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("没有挑战次数")}
            end;
        _ ->
            {false, ?T("年兽已休眠")}
    end;
%%限时年兽不可挑战状态
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_timer_monster_sleep}, _Args) ->
    {false, ?T("年兽已休眠")};
%%金色年兽不可挑战状态
do_action(_Role, _HolidayNian, _NianTile, _Ext, #holiday_nian_evt_data{type = ?holiday_nian_event_gold_monster_sleep}, _Args) ->
    {false, ?T("年兽已休眠")};
do_action(_, _, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%执行奖励
reward(Role, HolidayNian, NianTile, RewardIdList, Type) ->
    case do_reward(Role, HolidayNian, NianTile, RewardIdList, [], Type) of
        {NewRole, HolidayNian, NianTile, RewardList} ->
            {NewRole, HolidayNian, NianTile, RewardList};
        {false, Reason} ->
            {false, Reason}
    end.

%%执行奖励
do_reward(Role, HolidayNian, NianTile, [], RewardList, _Type) ->
    {Role, HolidayNian, NianTile, RewardList};
do_reward(Role, HolidayNian, NianTile = #nian_tile{index = Index}, [Id | Rest], OldRewardList, Type) ->
    case holiday_nian_data:get_reward(Id) of
        {?holiday_nian_reward_item, RewardList} when is_list(RewardList) ->
            Gain = format:val_to_gain(RewardList, holiday_nian),
            case Type =:= ?holiday_nian_event_red_packet orelse Type =:= ?holiday_nian_event_monster of
                 true ->
                    case role_gain:do(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("年兽活动"), ?LS("年兽活动事件奖励")),
                            do_reward(GainRole, HolidayNian, NianTile, Rest, RewardList ++ OldRewardList, Type);
                        _ ->
                            {false, ?T("获得物品奖励失败")}
                    end;
                _ ->
                    case role_gain:do_notice(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("年兽活动"), ?LS("年兽活动事件奖励")),
                            do_reward(GainRole, HolidayNian, NianTile, Rest, RewardList ++ OldRewardList, Type);
                        _ ->
                            {false, ?T("获得物品奖励失败")}
                    end
            end;
        {?holiday_nian_reward_prop, PropList} when is_list(PropList) ->
            case holiday_nian_bag:gain(HolidayNian, PropList) of
                {ok, NewHolidayNian} ->
                    ExtList = [{?holiday_nian_proto28205_4, EBaseId, ENum} || {EBaseId, ENum} <- PropList],
                    holiday_nian:push(Role, 28205, {Index, ExtList}),
                    do_reward(Role, NewHolidayNian, NianTile, Rest, PropList ++ OldRewardList, Type);
                {false, Reason} ->
                    {false, Reason}
            end;
        {?holiday_nian_reward_drop, DropList} when is_list(DropList) ->
            RewardList =
                case drop_lib:common_drop(Role, DropList) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, Val} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            Gain = format:val_to_gain(RewardList, holiday_nian),
            case Type =:= ?holiday_nian_event_red_packet orelse Type =:= ?holiday_nian_event_monster of
                true ->
                    case role_gain:do(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("年兽活动"), ?LS("年兽活动事件奖励")),
                            do_reward(GainRole, HolidayNian, NianTile, Rest, RewardList ++ OldRewardList, Type);
                        _ ->
                            {false, ?T("获得掉落奖励失败")}
                    end;
                _ ->
                    case role_gain:do_notice(Role, Gain) of
                        {ok, GainRole} ->
                            log:log_gain(Gain, Role, GainRole, ?LS("年兽活动"), ?LS("年兽活动事件奖励")),
                            do_reward(GainRole, HolidayNian, NianTile, Rest, RewardList ++ OldRewardList, Type);
                        _ ->
                            {false, ?T("获得掉落奖励失败")}
                    end
            end;
        _ ->
            {false, ?T("没有该类型的奖励")}
    end;
do_reward(_Role, _HolidayNian, _NianTile, _RewardIdList, _OldRewardList, _Type) ->
    {false, ?T("获得奖励参数错误")}.

%%特殊处理红包事件 最后要用call
special_handle_red_packet(Role = #role{id = Id, face_id = FaceId, name = Name, m_avatar = #m_avatar{used = AvatarBid}}, Args, EvtId) ->
    MaxPacketNum = ?holiday_nian_red_packet_max_num,
    RoleMaxRedPacketNum = ?holiday_nian_red_packet_day_limit,
    RoleRewardList = maps:get(reward_list, Args, []),
    RoleTodayNum = var:get_var(Role, day, ?var_day_holiday_nian_red_packet, 0),
    Flag = maps:get(flag, Args, ?false),
    case Flag of
        ?false ->
            log:save(task, {Role, 0, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            log:save(task, {Role, 2, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            case holiday_nian_mgr:get_holiday_nian() of
                #holiday_nian{last_red_packet_num = LastRedPacketNum, red_packet_information = RedPacketInformation, red_packet_radio = RedPacketRadio} ->
                    MaxPacketNum1 = round(MaxPacketNum * RedPacketRadio / 1000),
                    holiday_nian:push(Role, 28214, {?false, LastRedPacketNum, MaxPacketNum1, RoleTodayNum, RoleMaxRedPacketNum, RedPacketInformation, RoleRewardList}),
                    {ok, Role};
                _ ->
                    {ok, Role}
            end;
        _ ->
            case holiday_nian_mgr:call({get_red_packet, Id, Name, FaceId, AvatarBid, RoleRewardList}) of
                {ok, PushInformation, LastRedPacketNum, RedPacketRadio} ->
                    NewDayRedPacketNum = RoleTodayNum + 1,
                    NewRole = var:set_var(Role, day, ?var_day_holiday_nian_red_packet, NewDayRedPacketNum),
                    MaxPacketNum1 = round(MaxPacketNum * RedPacketRadio / 1000),
                    holiday_nian:push(NewRole, 28214, {?true, LastRedPacketNum, MaxPacketNum1, NewDayRedPacketNum, RoleMaxRedPacketNum, PushInformation, RoleRewardList}),
                    NewRole1 = role_trigger:fire(#evt_nian_red_packet{}, NewRole),
                    log:save(task, {NewRole1, 0, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
                    log:save(task, {NewRole1, 1, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
                    {ok, NewRole1};
                {false, Reason, RedPackerInformation, LastRedPacketNum, RedPacketRadio} ->
                    MaxPacketNum1 = round(MaxPacketNum * RedPacketRadio / 1000),
                    holiday_nian:push(Role, 28214, {?false, LastRedPacketNum, MaxPacketNum1, RoleTodayNum, RoleMaxRedPacketNum, RedPackerInformation, RoleRewardList}),
                    log:save(task, {Role, 0, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
                    log:save(task, {Role, 2, EvtId, ?LS("红包事件"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
                    {false, Reason};
                _ ->
                    {false, ?T("领取红包失败")}
            end
    end.

%%得到战力
get_power([], OldPower) ->
    OldPower;
get_power([#fight_object{fight_attr = Attr} | Rest], OldPower) ->
    Power = round(attr_data:partner_base_power(Attr) div 1000),
    get_power(Rest, Power + OldPower);
get_power(_, OldPower) ->
    OldPower.

%%完成日志
log_action(NewRole, Args, EvtId, Type) ->
    Flag = maps:get(combat, Args, ?false),
    case Flag =:= ?true of
        true ->
            holiday_nian:push(NewRole, 28224),
            skip;
        _ ->
            case holiday_nian_data:get_log_name(EvtId) of
                undefined ->
                    skip;
                Name ->
                    case Type of
                        ?holiday_nian_event_red_packet ->
                            skip;
                        _ ->
                            log:save(task, {NewRole, 0, EvtId, util:fbin(?LS("~ts"), [Name]), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
                            log:save(task, {NewRole, 1, EvtId, util:fbin(?LS("~ts"), [Name]), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")})
                    end,
                    log:save(join, {NewRole, ?LS("新年年兽事件参与"), util:fbin(?LS("~ts事件-完成"), [Name])})
            end
    end,

    NewRole1 =
        case var:get_var(NewRole, day, ?var_day_holiday_nian_log, {?false, ?false}) of
            {DayFirstEnter, ?false} ->
                log:save(join, {NewRole, ?LS("新年年兽"), ?LS("今日首次完成事件")}),
                var:set_var(NewRole, day, ?var_day_holiday_nian_log, {DayFirstEnter, ?true});
            _ ->
                NewRole
        end,
    NewRole1.








