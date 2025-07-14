%%----------------------------------------------------
%% 大富翁
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_maps).
-export([
    push/2
    ,push/3
    ,login/1
    ,init/0
    ,enter_map/2
    ,gm_update_stage/2
    ,dice/3
    ,trigger/2
    ,combat_over/4
    ,gm_add_develop/3
    ,check_stage_finish/2
    ,get_fight_information/2
    ,repair/0
    ,repair/1
]).
-include("common.hrl").
-include("role.hrl").
-include("monopoly_maps.hrl").
-include("holiday.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("arena.hrl").
-include("guild.hrl").
-include("monopoly_dungeons.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include_lib("home.hrl").
-include_lib("activity.hrl").
-include_lib("var.hrl").
-include("trigger.hrl").
-include("partner.hrl").

%% @doc 修复大富翁在战斗时切换地图数据覆盖
repair() ->
    role_group:apply(world, {?MODULE, repair, []}).
repair(Role = #role{name = Name, m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{camp_id = CampId, stage_list = StageList}}) ->
    Flag = var:get_var(Role, other, ?var_other_monopoly_maps_repair, ?false),
    case Flag =:= ?false of
        true ->
            {ok, NewRole1} =
            case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
                #holiday{camp_id = CampId} ->
                    case lists:keyfind(1, #stage.id, StageList) of
                        #stage{} ->
                            case lists:keyfind(2, #stage.id, StageList) of
                                #stage{} ->
                                    {ok, Role};
                                _ ->
                                    Length = [1 || #stage{id = 1} <- StageList],
                                    case Length > 1 of
                                        true ->
                                            StageList1 = lists:keydelete(1, #stage.id, StageList),
                                            StageList2 = [#stage{id = 2} | StageList1],
                                            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = 1, stage_list = StageList2},
                                            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                                            {ok, NewRole};
                                        _ ->
                                            StageList2 = [#stage{id = 2} | StageList],
                                            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = 1, stage_list = StageList2},
                                            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                                            {ok, NewRole}
                                    end
                            end;
                        _ ->
                            case lists:keyfind(2, #stage.id, StageList) of
                                #stage{} ->
                                    Length = [1 || #stage{id = 2} <- StageList],
                                    case Length > 1 of
                                        true ->
                                            StageList1 = lists:keydelete(2, #stage.id, StageList),
                                            StageList2 = [#stage{id = 1} | StageList1],
                                            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = 2, stage_list = StageList2},
                                            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                                            {ok, NewRole};
                                        _ ->
                                            StageList2 = [#stage{id = 1} | StageList],
                                            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = 2, stage_list = StageList2},
                                            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                                            {ok, NewRole}
                                    end;
                                _ ->
                                    ?INFO("大富翁修复数据异常~ts 信息~w",[Name, StageList]),
                                    {ok, Role}
                            end
                    end;
                _ ->
                    {ok, Role}
            end,
            NewRole2 = var:set_var(NewRole1, other, ?var_other_monopoly_maps_repair, ?true),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end.


%% @doc gm加探索度
gm_add_develop(StageId, Develop, Role = #role{guild_bag = #guild_bag{id = Gid}, m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}) ->
    NewRole =
    case lists:keyfind(StageId, #stage.id, StageList) of
        Stage = #stage{develop = OldDevelop} ->
            NewStage = Stage#stage{develop = OldDevelop + Develop},
            NewStageList = lists:keystore(StageId, #stage.id, StageList, NewStage),
            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
            Role#role{m_monopoly_maps = NewMonopolyMaps};
        _ ->
            Role
    end,
    add_dungeons_develop(StageId, Develop, Gid),
    NewRole.

%% @doc gm命令刷地图
gm_update_stage(Id, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}) ->
    case lists:keyfind(Id, #stage.id, StageList) of
        Stage = #stage{} ->
            case update_stage(Stage) of
                NewStage = #stage{} ->
                    NewStageList = lists:keystore(Id, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                    push(NewRole, 27401, Id),
                    NewRole;
                _ ->
                    Role
            end;
        _ ->
            Role
    end.

%% @doc 初始化
init() ->
    #m_monopoly_maps{}.

%% @doc 推送相关协议
-spec push(#role{}, pos_integer()) -> ok.
push(Role = #role{m_monopoly_maps = #m_monopoly_maps{camp_id = CampId, stage_list = StageList}}, Code = 27400) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId, end_time = EndTime} ->
            Stages = get_stages(StageList, Role),
            role:pack_send(Code, {?true, EndTime, Stages});
        _ ->
            role:pack_send(Code, {?false, 0, []})
    end,
    ok;
push(_, _) ->
    ok.

%% @doc 推送相关协议
-spec push(#role{}, pos_integer(), pos_integer()) -> ok.
push(Role = #role{m_monopoly_maps = #m_monopoly_maps{camp_id = CampId, stage_list = StageList}, guild_bag = #guild_bag{id = Gid}, m_home = #m_home{look_id = LookId}}, Code = 27401, Id) when is_integer(Id) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            GuildDevelop = case get_guild_develop(Id, Gid) of
                               {ok, GD} ->
                                   GD;
                               _ ->
                                   0
                           end,
            role_trigger:async_fire(Role, #evt_monopoly_develop{stage_id = Id, develop = GuildDevelop}),
            case lists:keyfind(Id, #stage.id, StageList) of
                Stage = #stage{status = ?monopoly_status_normal} ->
                    role:pack_send(Code, {?true, <<>>, Stage, 0, GuildDevelop, LookId});
                Stage = #stage{pos = Pos, events = EventList} ->
                    case lists:keyfind(Pos, 1, EventList) of
                        {_, Type} ->
                            role:pack_send(Code, {?true, <<>>, Stage, Type, GuildDevelop, LookId});
                        _ ->
                            role:pack_send(Code, {?false, ?T("没有该地图"), #stage{}, 0, 0, 0})
                    end;
                _ ->
                    role:pack_send(Code, {?false, ?T("没有该地图"), #stage{}, 0, 0, 0})
            end;
        _ ->
            role:pack_send(Code, {?false, ?T("活动没开始"), #stage{}, 0, 0, 0})
    end,
    ok;
push(_, Code = 27401, Msg) ->
    role:pack_send(Code, {?false, Msg, #stage{}, 0, 0, 0}),
    ok;
push(_, Code = 27403, Data) ->
    role:pack_send(Code, Data),
    ok;
push(_, Code = 27404, Data) ->
    role:pack_send(Code, Data),
    ok;
push(_Role, Code = 27405, Data) ->
    role:pack_send(Code, Data),
    ok;
push(#role{m_monopoly_maps = #m_monopoly_maps{stage_list = StageList}}, Code = 27408, StageId) when is_integer(StageId) ->
    Data =
    case lists:keyfind(StageId, #stage.id, StageList) of
        #stage{buffs = Buffs, flag_num = FlagNum} when FlagNum > 0 ->
            ClientBuffs = [{Type, Num} || {Type, Num, _} <- Buffs],
            ClientBuffs1 = [{4, FlagNum} | ClientBuffs],
            ClientBuffs1;
        #stage{buffs = Buffs} ->
            ClientBuffs = [{Type, Num} || {Type, Num, _} <- Buffs],
            ClientBuffs;
        _ ->
            []
    end,
    role:pack_send(Code, {StageId, Data}),
    ok;
push(_Role, Code = 27409, Data) ->
    role:pack_send(Code, Data),
    ok;
push(_, _, _) ->
    ok.

%% @doc 得到战斗事件对方信息
-spec get_fight_information(#role{}, pos_integer()) -> {ok, tuple(), #role{}}.
get_fight_information(Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}, StageId) ->
    case check_trigger(Role) of
        {ok, Type, Stage = #stage{id = StageId, combat_id = {0, _, _}}} when Type =:= ?monopoly_event_trap orelse Type =:= ?monopoly_event_boss ->
            {FightType, FightId, FightName} = get_fight_id_name(Type, Role),
            NewStage = Stage#stage{combat_id = {FightType, FightId, FightName}},
            NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
            {Data, NewRole1} = get_fight_client(FightType, FightId, FightName, NewRole, Type, Stage),
            {ok, Data, NewRole1};
        {ok, Type, Stage = #stage{combat_id = {FightType, FightId, FightName}}} ->
            {Data, NewRole} = get_fight_client(FightType, FightId, FightName, Role, Type, Stage),
            {ok, Data, NewRole};
        _ ->
            {false, ?T("没有信息")}
    end.

%% @doc 判断是否通关
-spec check_stage_finish(#role{}, pos_integer()) -> true | false.
check_stage_finish(Role = #role{m_monopoly_maps = #m_monopoly_maps{stage_list = StageList}}, StageId) ->
    Stages = get_stages(StageList, Role),
    case lists:keyfind(StageId, 1, Stages) of
        {_, ?false, _, _} ->
            true;
        _ ->
            false
    end.


%% @doc 登录时检查活动状态
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{pid = Pid, id = RoleId, m_monopoly_maps = #m_monopoly_maps{camp_id = CampId}}) ->
    NewRole1 =
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            activity_self:set_activity(?activity_icon_monopoly_maps, ?activity_status_start, []),
            Role;
        #holiday{camp_id = NewCampId} ->
            activity_self:set_activity(?activity_icon_monopoly_maps, ?activity_status_start, []),
            NewMonopoly = init_monopoly(NewCampId),
            NewRole = Role#role{m_monopoly_maps = NewMonopoly},
            var:set_role_var(RoleId, other, ?var_role_var_worship_monopoly_dungeons, 0),    %% 清空圣夜奇境排行榜点赞数
            NewRole0 = var:set_var(NewRole, other, ?var_other_monopoly_maps_fist, []),
            NewRole0;
        _ when CampId > 0 ->
            activity_self:set_activity(?activity_icon_monopoly_maps, ?activity_status_end, []),
            NewMonopoly = #m_monopoly_maps{},
            NewRole = Role#role{m_monopoly_maps = NewMonopoly},
            role:apply(async, Pid, {?MODULE, push, [27400]}),
            NewRole;
        _ ->
            Role
    end,
    {ok, NewRole2} = repair(NewRole1),
    {ok, NewRole2}.

%% @doc 进入地图
-spec enter_map(pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
enter_map(Id, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}) ->
    case check_enter_cond(Id, Role) of
        {ok, first, Stage} ->
            case update_stage(Stage) of
                NewStage = #stage{} ->
                    NewStageList = lists:keystore(Id, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = Id, stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                    push(NewRole, 27401, Id),
                    {ok, NewRole};
                {false, Reason} ->
                    push(Role, 27401, Reason),
                    {false, Reason}
            end;
        ok ->
            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{id = Id},
            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
            push(NewRole, 27401, Id),
            {ok, NewRole};
        {false, Reason} ->
            push(Role, 27401, Reason),
            {false, Reason}
    end.

%% @doc 扔骰子
-spec dice(pos_integer(), pos_integer(), #role{}) -> {ok, pos_integer(), #role{}} | {false, string()}.
dice(Type, Num, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}, guild_bag = #guild_bag{id = Gid, pid = GPid}}) ->
    case check_dice_cond(Type, Num, Role) of
        {ok, NewPos, AddNum, Stage = #stage{id = StageId, develop = OldDevelop, flag_num = FlagNum, buffs = BuffList, events = EventList}} ->
            case loss_dice(Type, Role) of
                {ok, LossRole, Loss} ->
                    %%特殊处理flag事件
                    {FinalStage, FinalRole} =
                    case FlagNum > 0 of
                        true ->
                            Flag =
                                case AddNum =:= FlagNum of
                                    true ->
                                        put(flag, ?true),
                                        ?true;
                                    _ ->
                                        ?false
                                end,
                            Stage1 = Stage#stage{flag_num = 0},
                            case reward_trigger(?monopoly_event_flag, Flag, Stage1, LossRole) of
                                {ok, Stage2, Role1} ->
                                    {Stage2, Role1};
                                _ ->
                                    {Stage1, LossRole}
                            end;
                        _ ->
                            {Stage, LossRole}
                    end,

                    %%特殊处理奖励多倍buff
                    {NewOldDevelop, AddDevelop} =
                    case lists:keyfind(?monopoly_buff_reward, 1, BuffList) of
                        {_, RewardNum, Time} when RewardNum > 0 ->
                            {OldDevelop + Time, Time};
                        _ ->
                            {OldDevelop + 1, 1}
                    end,

                    NewStage = FinalStage#stage{pos = NewPos, develop = NewOldDevelop, status = ?monopoly_status_event},
                    case is_pid(GPid) of
                        true ->
                            notice:alert(util:fbin(?T("探索值~ts~ts"), [color:format({green, ?T("+")}), color:format({green, AddDevelop})]));
                        _ ->
                            skip
                    end,

                    NewStageList = lists:keystore(StageId, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = FinalRole#role{m_monopoly_maps = NewMonopolyMaps},
                    GuildDevelop =
                        case get_guild_develop(StageId, Gid) of
                            {ok, OldGuildDevelop} ->
                                OldGuildDevelop + AddDevelop;
                            _ ->
                                0
                        end,
                    add_dungeons_develop(StageId, AddDevelop, Gid),
                    %%记录步数
                    case get(monopoly_num) of
                        NumList when is_list(NumList) ->
                            NewNumList = lists:keystore(StageId, 1, NumList, {StageId, AddNum}),
                            put(monopoly_num, NewNumList);
                        _ ->
                            put(monopoly_num, [{StageId, AddNum}])
                    end,

                    NewEventType =
                    case lists:keyfind(NewPos, 1, EventList) of
                        {_, EventType} ->
                            EventType;
                        _ ->
                            0
                    end,
                    log:log_gain(Loss, Role, NewRole, ?LS("大富翁扔骰子"), ?LS("道具消耗")),
                    NewRole1 = role_trigger:fire([#evt_monopoly_dice{type = Type}, #evt_monopoly_develop{stage_id = StageId, develop = GuildDevelop}], NewRole),
                    push(NewRole1, 27408, StageId),
                    monopoly_dungeons:push(NewRole1, 27500, StageId),
                    {ok, AddNum, NewPos, NewOldDevelop, NewEventType, StageId, GuildDevelop, NewRole1};
                _ ->
                    {false, ?T("道具不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 触发事件
-spec trigger(list(), #role{}) -> {ok, #role{}} | {false, string()}.
trigger(ArgsList, Role) ->
    case check_trigger(Role) of
        {ok, Type, Stage} ->
            case trigger(Type, Stage, Role, ArgsList) of
                {ok, TriggerStage = #stage{id = Id, pos = Pos}, TriggerRole} ->
                    push(Role, 27404, {?true, <<>>, Pos, ?monopoly_event_normal, Id}),
                    FinalRole = trigger_final(TriggerStage, TriggerRole),
                    NewRole = special_final(Type, Id, FinalRole),
                    push(NewRole, 27408, Id),
                    {ok, NewRole};
                %%特殊处理战斗事件 战斗事件等战斗结束再做奖励和事件更新
                {fight, TriggerStage = #stage{id = Id}, TriggerRole = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}} ->
                    NewStageList = lists:keyreplace(Id, #stage.id, StageList, TriggerStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = TriggerRole#role{m_monopoly_maps = NewMonopolyMaps},
                    push(NewRole, 27408, Id),
                    NewRole,
                    {ok, NewRole};
                {false, Reason} ->
                    {false, Reason}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_monopoly_maps = #m_monopoly_maps{stage_list = StageList}},
    #combat_result{result = Result}, #combat{},
    {Type, StageId}) ->
    case lists:keyfind(StageId, #stage.id, StageList) of
        Stage = #stage{id = OldId, pos = OldPos} ->
            Flag =
            case Result of
                ?COMBAT_RESULT_WIN ->
                    ?true;
                _ ->
                    ?false
            end,
            case reward_trigger(Type, Flag, Stage, Role) of
                {ok, TriggerStage = #stage{id = Id, pos = Pos}, TriggerRole} ->
                    push(Role, 27404, {?true, <<>>, Pos, ?monopoly_event_normal, Id}),
                    FinalRole = trigger_final(TriggerStage, TriggerRole),
                    NewRole = special_final(Type, Id, FinalRole),
                    push(NewRole, 27408, StageId),
                    {ok, NewRole};
                {false, _Reason} ->
                    push(Role, 27404, {?true, <<>>, OldPos, ?monopoly_event_normal, OldId}),
                    FinalRole = trigger_final(Stage, Role),
                    NewRole = special_final(Type, OldId, FinalRole),
                    push(NewRole, 27408, StageId),
                    {ok, NewRole}
            end;
        _ ->
            {ok, Role}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%转换阶段信息给客户端
get_stages(StageList, #role{guild_bag = #guild_bag{id = Gid}}) ->
    Now = date:unixtime(),
    case monopoly_dungeons:get_monopoly_dungeons(Gid) of
        #monopoly_dungeons{stage_list = DungeonsStageList} ->
            SortStageList = lists:keysort(#stage.id, StageList),
            Stages = do_get_stages(SortStageList, DungeonsStageList, [], 0, Now),
            Stages;
        _ ->
            SortStageList = lists:keysort(#stage.id, StageList),
            Stages = do_get_stages(SortStageList, [], [], 0, Now),
            Stages
    end.

%%转换阶段信息给客户端
do_get_stages([], _, OldList, _, _) ->
    OldList;
do_get_stages([#stage{id = Id, develop = Develop} | Rest], DungeonsStageList, OldList, LastDevelop, Now) ->
    case monopoly_maps_data:get_id_limit(Id) of
        {StartUnixTime, NeedDevelop}  when Now >= StartUnixTime ->
            case lists:keyfind(Id, #dungeons_stage.id, DungeonsStageList) of
                #dungeons_stage{develop = GuildDevelop} when LastDevelop >= NeedDevelop ->
                    do_get_stages(Rest, DungeonsStageList, [{Id, ?false, Develop, GuildDevelop} | OldList], GuildDevelop, Now);
                _ when NeedDevelop =:= 0 ->
                    do_get_stages(Rest, DungeonsStageList, [{Id, ?false, Develop, 0} | OldList], 0, Now);
                _ ->
                    do_get_stages(Rest, DungeonsStageList, [{Id, ?true, 0, 0} | OldList], 0, Now)
            end;
        _ ->
            do_get_stages(Rest, DungeonsStageList, [{Id, ?true, 0, 0} | OldList], 0, Now)
    end;
do_get_stages(_, _, OldList, _, _) ->
    OldList.

%%活动开始时刷新大富翁
init_monopoly(NewCampId) ->
    AllStage = [#stage{id = Id} || Id <- monopoly_maps_data:get_all_id()],
    NewMonopoly = #m_monopoly_maps{camp_id = NewCampId, stage_list = AllStage},
    NewMonopoly.

%%刷新该地图事件 （保留探索度）
update_stage(Stage) ->
    do_update_stage([map, grid, event, summary], Stage, #{}).

%%刷新该地图事件
do_update_stage([], Stage, _) ->
    Stage;
do_update_stage([First | Rest], Stage, Args) ->
    case do_update_stage(First, Stage, Args) of
        ok ->
            do_update_stage(Rest, Stage, Args);
        {ok, NewArgs} ->
            do_update_stage(Rest, Stage, NewArgs);
        {ok, NewArgs, NewState} ->
            do_update_stage(Rest, NewState, NewArgs);
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("事件生成失败")}
    end;
do_update_stage(map, #stage{id = Id}, Args) ->
    case monopoly_maps_data:get_map_id(Id) of
        MapList when is_list(MapList) ->
            case util:rand_list(MapList) of
                MapId when is_integer(MapId) ->
                    {ok, Args#{map_id => MapId}};
                _ ->
                    {false, ?T("地图配置错误")}
            end;
        _ ->
            {false, ?T("地图配置错误")}
    end;
do_update_stage(grid, #stage{id = Id}, Args) ->
    case monopoly_maps_data:get_map_max_grid(Id) of
        MaxGrid when is_integer(MaxGrid) ->
            {ok, Args#{max_grid => MaxGrid}};
        _ ->
            {false, ?T("格子数配置错误")}
    end;
do_update_stage(event, _, Args = #{map_id := MapId}) ->
    EventsDataList = monopoly_maps_data:get_events(),
    EventList = filtrate(EventsDataList, MapId, []),
    {ok, Args#{event_list => EventList}};
do_update_stage(summary, Stage, Args = #{map_id := MapId, max_grid := MaxGrid, event_list := EventList}) ->
    NewEventList = summary_event(1, MaxGrid, EventList, []),
    NewStage = Stage#stage{pos = 1, map_id = MapId, events = NewEventList, status = ?monopoly_status_normal},
    {ok, Args, NewStage};
do_update_stage(_, _, _) ->
    {false, ?T("参数错误")}.

%%整合事件
summary_event(Pos, MaxGrid, _, OldEvents) when Pos > MaxGrid ->
        OldEvents;
summary_event(Pos, MaxGrid, EventList, OldEvents) ->
        case lists:keyfind(Pos, 1, EventList) of
            {Pos, Type} ->
                summary_event(Pos + 1, MaxGrid, EventList, [{Pos, Type} | OldEvents]);
            _ ->
                summary_event(Pos + 1, MaxGrid, EventList, [{Pos, ?monopoly_event_normal} | OldEvents])
        end.

%%筛选事件
filtrate([], _, EventList) ->
    EventList;
filtrate([{MapId, Type, [MinNum, MaxNum], PosList} | Rest], MapId, EventList) ->
    Num = util:rand(MinNum, MaxNum),
    case util:rand_list_n(PosList, Num) of
        NowPosList when is_list(NowPosList) ->
            TypePos = [{Pos, Type} || Pos <- NowPosList],
            filtrate(Rest, MapId, TypePos ++ EventList);
        _ ->
            filtrate(Rest, MapId, EventList)
    end;
filtrate([_ | Rest], MapId, EventList) ->
    filtrate(Rest, MapId, EventList);
filtrate(_, _, EventList) ->
    EventList.

%%检查进入地图条件
check_enter_cond(Id, Role = #role{m_monopoly_maps = #m_monopoly_maps{camp_id = CampId, stage_list = StageList}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            Stages = get_stages(StageList, Role),
            case lists:keyfind(Id, 1, Stages) of
                {_, ?false, _, _} ->
                    case lists:keyfind(Id, #stage.id, StageList) of
                        Stage = #stage{events = []} ->
                            {ok, first, Stage};
                        #stage{} ->
                            ok;
                        _ ->
                            {false, ?T("没有该地图")}
                    end;
                _ ->
                    {false, ?T("该地图还未解锁")}
            end;
        _ ->
            {false, ?T("活动没开始")}
    end.

%%扔骰子道具扣除
loss_dice(Type, Role) ->
    ItemId =
        case Type of
            ?monopoly_type_dice ->
                ?monopoly_dice_id;
            _ ->
                ?monopoly_secret_id
        end,
    Loss = format:val_to_loss([{ItemId, 1}], holiday_item),
    case role_gain:do(Role, Loss) of
        {ok, NewRole} ->
            {ok, NewRole, Loss};
        _ ->
            {false, ?T("道具不足")}
    end.

%%扔骰子条件检测
check_dice_cond(Type, Num, Role = #role{m_monopoly_maps = #m_monopoly_maps{id = Id, camp_id = CampId, stage_list = StageList}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            case lists:keyfind(Id, #stage.id, StageList) of
                #stage{status = ?monopoly_status_event} ->
                    {false, ?T("当前状态下不能扔骰子")};
                Stage = #stage{pos = Pos} when Type =:= ?monopoly_type_dice ->
                    {MinNum, MaxNum} = ?monopoly_dice_rand,
                    RandNum = util:rand(MinNum, MaxNum),
                    case  monopoly_maps_data:get_map_max_grid(Id) of
                        MaxGrid when is_integer(MaxGrid) ->
                            NewPos = min(MaxGrid, Pos + RandNum),
                            AddNum = max(0, NewPos - Pos),
                            {ok, NewPos, AddNum, Stage};
                        _ ->
                            {false, ?T("配置数据错误")}
                    end;
                Stage = #stage{pos = Pos} when Type =:= ?monopoly_type_secret ->
                    {MinNum, MaxNum} = ?monopoly_secret_rand,
                    case  monopoly_maps_data:get_map_max_grid(Id) of
                        MaxGrid when is_integer(MaxGrid), Num >= MinNum, Num =< MaxNum ->
                            NewPos = min(MaxGrid, Pos + Num),
                            AddNum = max(0, NewPos - Pos),
                            {ok, NewPos, AddNum, Stage};
                        MaxGrid when is_integer(MaxGrid) ->
                            {false, ?T("点数不在可选择的范围内")};
                        _ ->
                            {false, ?T("配置数据错误")}
                    end;
                _ ->
                    {false, ?T("当前不在地图内")}
            end;
        _ ->
            {false, ?T("当前没有活动")}
    end.

%%触发事件
trigger(?monopoly_event_normal, Stage, Role, _) ->
    reward_trigger(?monopoly_event_normal, ?true, Stage, Role);
trigger(Type = ?monopoly_event_trap, Stage = #stage{buffs = BuffList}, Role, Args) ->
    case lists:keyfind(?monopoly_buff_win, 1, BuffList) of
        {BuffType, Num, _Time} when Num >= 1 ->
            NewStage = subtraction(BuffType, Stage),
            put(win_buff, ?true),
            reward_trigger(Type, ?true, NewStage, Role);
        _ ->
            trigger_fight(Type, Stage, Role, Args)
    end;
trigger(?monopoly_event_pumpkin, Stage, Role, _) ->
    reward_trigger(?monopoly_event_pumpkin, ?true, Stage, Role);
trigger(?monopoly_event_fight, Stage = #stage{id = Id}, Role, [{_, Choice, _}]) ->
    SystemChoice = util:rand_list([?fist, ?cloth, ?scissor]),
    Result =
        case SystemChoice =:= Choice of
            true ->
                ?monopoly_deuce;
            _ when (Choice =:= ?fist andalso SystemChoice =:= ?scissor) orelse
                (Choice =:= ?cloth andalso SystemChoice =:= ?fist) orelse
                (Choice =:= ?scissor andalso SystemChoice =:= ?cloth) ->
                ?monopoly_win;
            _ ->
                ?monopoly_lose
        end,
    push(Role, 27405, {Id, Choice, SystemChoice, Result}),
    Flag =
        case Result of
            ?monopoly_win ->
                ?true;
            _ ->
                ?false
        end,
    reward_trigger(?monopoly_event_fight, Flag, Stage, Role);
trigger(?monopoly_event_mystery, Stage = #stage{buffs = BuffList}, Role, [{_, QuestionId, Choice}]) ->
    case monopoly_maps_data:get_mystery_reward(QuestionId) of
        RewardDataList when is_list(RewardDataList) ->
            case lists:keyfind(Choice, 1, RewardDataList) of
                {_, RewardList} ->
                    %%特殊处理奖励多倍Buff
                    BuffStage = subtraction(?monopoly_buff_reward, Stage),
                    reward_trigger1(RewardList, BuffStage, Role, [], BuffList);
                _ ->
                    {false, ?T("没有该选项")}
            end;
        _ ->
            {false, ?T("没有该题目")}
    end;
trigger(?monopoly_event_packet, Stage, Role, _) ->
    reward_trigger(?monopoly_event_packet, ?true, Stage, Role);
trigger(Type = ?monopoly_event_boss, Stage = #stage{buffs = BuffList}, Role, Args) ->
    case lists:keyfind(?monopoly_buff_win, 1, BuffList) of
        {BuffType, Num, _Time} when Num >= 1 ->
            put(win_buff, ?true),
            NewStage = subtraction(BuffType, Stage),
            reward_trigger(Type, ?true, NewStage, Role);
        _ ->
            trigger_fight(Type, Stage, Role, Args)
    end;
trigger(?monopoly_event_go, Stage, Role, _) ->
    reward_trigger(?monopoly_event_go, ?true, Stage, Role);
trigger(?monopoly_event_vodka, Stage, Role, _) ->
    reward_trigger(?monopoly_event_vodka, ?true, Stage, Role);
trigger(?monopoly_event_faith, Stage, Role, _) ->
    reward_trigger(?monopoly_event_faith, ?true, Stage, Role);
trigger(?monopoly_event_magic, Stage, Role, _) ->
    reward_trigger(?monopoly_event_magic, ?true, Stage, Role);
trigger(?monopoly_event_end, Stage, Role, _) ->
    reward_trigger(?monopoly_event_end, ?true, Stage, Role);
trigger(?monopoly_event_flag, Stage, Role, [{_, FlagNum, _}]) ->
    NewStage = Stage#stage{flag_num = FlagNum},
    {ok, NewStage, Role};
trigger(?monopoly_event_start, Stage, Role, _) ->
    reward_trigger(?monopoly_event_start, ?true, Stage, Role);
trigger(_, _, _, _) ->
    {false, ?T("没有该类型的事件")}.

%%事件奖励
reward_trigger(Type, Flag, Stage = #stage{buffs = BuffList}, Role) ->
    %%先判断是给胜利奖励还是给失败奖励
    case monopoly_maps_data:get_reward_id(Type) of
        {WinList, _} when Flag =:= ?true, is_list(WinList) ->
            %%特殊处理奖励多倍Buff
            BuffStage = subtraction(?monopoly_buff_reward, Stage),
            reward_trigger1(WinList, BuffStage, Role, [], BuffList);
        {_, FalseList} when is_list(FalseList) ->
            %%特殊处理奖励多倍Buff
            BuffStage = subtraction(?monopoly_buff_reward, Stage),
            reward_trigger1(FalseList, BuffStage, Role, [], BuffList);
        _ ->
            {false, ?T("没有奖励")}
    end.
reward_trigger1([], Stage = #stage{id = StageId}, Role, RewardList, BuffList) ->
    Gain = format:val_to_gain(RewardList, monopoly_maps),
    case role_gain:do(Role, Gain) of
        {ok, NewRole} ->
            RewardBuff =
                case lists:keyfind(?monopoly_buff_reward, 1, BuffList) of
                    {_, Num, _} when Num >= 1 ->
                        [?monopoly_buff_reward];
                    _ ->
                        []
                end,
            WinBuff =
            case get(win_buff) of
                    ?true ->
                        put(win_buff, ?false),
                        [?monopoly_buff_win];
                _ ->
                    []
            end,
            Flag =
                case get(flag) of
                    ?true ->
                        put(flag, ?false),
                        [4];
                    _ ->
                        []
                end,
            AllBuff = RewardBuff ++ WinBuff ++ Flag,
            push(NewRole, 27409, {StageId, AllBuff, RewardList}),
            log:log_gain(Gain, Role, NewRole, ?LS("大富翁事件奖励"), ?LS("获得奖励")),
            {ok, Stage, NewRole};
        _ ->
            {false, ?T("获得奖励失败")}
    end;
reward_trigger1([Id | Rest], Stage, Role, RewardList, BuffList) ->
    %%特殊处理奖励多倍Buff
    NewTime =
    case lists:keyfind(?monopoly_buff_reward, 1, BuffList) of
        {_, Num, Time} when Num >= 1 ->
            Time;
        _ ->
            1
    end,
    %%获得奖励类型
    case monopoly_maps_data:get_reward(Id) of
        {RewardType, DataNum, DataArgs, BuffReward} ->
            case reward_trigger2(RewardType, {DataNum * NewTime, DataArgs, BuffReward}, Stage, Role, RewardList) of
                ok ->
                    reward_trigger1(Rest, Stage, Role, RewardList, BuffList);
                {ok, NewStage = #stage{}, NewRole = #role{}, NewRewardList} ->
                    reward_trigger1(Rest, NewStage, NewRole, NewRewardList, BuffList);
                {ok, NewStage = #stage{}} ->
                    reward_trigger1(Rest, NewStage, Role, RewardList, BuffList);
                {ok, NewRole = #role{}} ->
                    reward_trigger1(Rest, Stage, NewRole, RewardList, BuffList);
                {ok, NewRewardList} when is_list(NewRewardList) ->
                    reward_trigger1(Rest, Stage, Role, NewRewardList, BuffList);
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("获得奖励失败")}
            end;
        _ ->
            {false, ?T("配置错误")}
    end;
reward_trigger1(_, _, _, _, _) ->
    {false, ?T("参数错误")}.

reward_trigger2(?reward_item, {Num, [BaseId], _}, _Stage, _Role, RewardList) ->
    {ok, [{BaseId, Num} | RewardList]};
reward_trigger2(?reward_randomBuff_Boss, {Num, BuffList, BuffReward}, _Stage, Role = #role{guild_bag = #guild_bag{pid = Pid}}, RewardList) ->
    case is_pid(Pid) of
        true ->
            AddBuffList = rand_buff_list(Num, BuffList, []),
            GetReward = get_buff_reward(AddBuffList, BuffReward, []),
            add_monopoly_dungeons_buff(AddBuffList, Role),
            {ok, GetReward ++ RewardList};
        _ ->
            {ok, RewardList}
    end;
reward_trigger2(?reward_rewardDouble, {Num, [Time], BuffReward}, Stage = #stage{buffs = BuffList}, Role, RewardList) ->
    NewBuffList =
        case lists:keyfind(?monopoly_buff_reward, 1, BuffList) of
            {_, OldNum, _} ->
                BuffList1 = lists:keyreplace(?monopoly_buff_reward, 1, BuffList, {?monopoly_buff_reward, OldNum + Num, Time}),
                BuffList1;
            _ ->
                BuffList1 = [{?monopoly_buff_reward, Num, Time} | BuffList],
                BuffList1
        end,
    NewStage = Stage#stage{buffs = NewBuffList},
    NewBuffReward = [{BaseId, Num} || {BaseId, _} <- BuffReward],
    {ok, NewStage, Role, NewBuffReward ++ RewardList};
reward_trigger2(?reward_DamageDoubleBuff, {Num, SkillIds, BuffReward}, Stage = #stage{buffs = BuffList}, Role, RewardList) ->
    NewBuffList =
        case lists:keyfind(?monopoly_buff_fight, 1, BuffList) of
            {_, OldNum, _} ->
                BuffList1 = lists:keyreplace(?monopoly_buff_fight, 1, BuffList, {?monopoly_buff_fight, OldNum + Num, SkillIds}),
                BuffList1;
            _ ->
                BuffList1 = [{?monopoly_buff_fight, Num, SkillIds} | BuffList],
                BuffList1
        end,
    NewStage = Stage#stage{buffs = NewBuffList},
    NewBuffReward = [{BaseId, Num} || {BaseId, _} <- BuffReward],
    {ok, NewStage, Role, NewBuffReward ++ RewardList};
reward_trigger2(?reward_battleWin, {Num, _, BuffReward}, Stage = #stage{buffs = BuffList}, Role, RewardList) ->
    NewBuffList =
        case lists:keyfind(?monopoly_buff_win, 1, BuffList) of
            {_, OldNum, _} ->
                BuffList1 = lists:keyreplace(?monopoly_buff_win, 1, BuffList, {?monopoly_buff_win, OldNum + Num, 0}),
                BuffList1;
            _ ->
                BuffList1 = [{?monopoly_buff_win, Num, 0} | BuffList],
                BuffList1
        end,
    NewStage = Stage#stage{buffs = NewBuffList},
    NewBuffReward = [{BaseId, Num} || {BaseId, _} <- BuffReward],
    {ok, NewStage, Role, NewBuffReward ++ RewardList};
reward_trigger2(?reward_blank, _, Stage, _Role, _) ->
    {ok, Stage};
reward_trigger2(_, _, _, _, _) ->
    {false, ?T("没有该事件")}.


%%触发事件条件检测
check_trigger(Role = #role{m_monopoly_maps = #m_monopoly_maps{camp_id = CampId, id = Id, stage_list = StageList}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            case lists:keyfind(Id, #stage.id, StageList) of
                Stage = #stage{status = ?monopoly_status_event, pos = Pos, events = EventsList} ->
                    case lists:keyfind(Pos, 1, EventsList) of
                        {_, Type} ->
                            {ok, Type, Stage};
                        _ ->
                            {false, ?T("没有该位置")}
                    end;
                #stage{status = ?monopoly_status_normal} ->
                    {false, ?T("当前没有事件发生")};
                _ ->
                    {false, ?T("当前不在地图内")}
            end;
        _ ->
            {false, ?T("活动没开始")}
    end.

%%触发事件后数据结构处理
trigger_final(Stage = #stage{id = StageId, pos = Pos, events = EventsList}, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}) ->
    case monopoly_maps_data:get_map_max_grid(StageId) of
        Pos when is_integer(Pos) ->
            case update_stage(Stage) of
                NewStage = #stage{} ->
                    NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                    push(NewRole, 27401, StageId),
                    NewRole;
                _ ->
                    NewEventsList = lists:keyreplace(Pos, 1, EventsList, {Pos, ?monopoly_event_normal}),
                    NewStage = Stage#stage{status = ?monopoly_status_normal, events = NewEventsList},
                    NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                    NewRole
            end;
        _ ->
            NewEventsList = lists:keyreplace(Pos, 1, EventsList, {Pos, ?monopoly_event_normal}),
            NewStage = Stage#stage{status = ?monopoly_status_normal, events = NewEventsList},
            NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
            NewRole
    end.

%%特殊处理冲鸭事件
special_final(?monopoly_event_go, Id, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}, guild_bag = #guild_bag{id = Gid, pid = GPid}}) ->
    case lists:keyfind(Id, #stage.id, StageList) of
        Stage = #stage{pos = Pos, develop = OldDevelop, buffs = BuffList, events = EventList} ->
            AddNum =
                case get(monopoly_num) of
                    NumList when is_list(NumList) ->
                        case lists:keyfind(Id, 1, NumList) of
                            {_, Num} ->
                                Num;
                            _ ->
                                1
                        end;
                    _ ->
                        1
                end,
            case monopoly_maps_data:get_map_max_grid(Id) of
                MaxGrid when is_integer(MaxGrid) ->
                    NewPos = min(MaxGrid, Pos + AddNum),
                    %%特殊处理奖励多倍buff
                    {NewOldDevelop, AddDevelop} =
                        case lists:keyfind(?monopoly_buff_reward, 1, BuffList) of
                            {_, RewardNum, Time} when RewardNum > 0 ->
                                {OldDevelop + Time, Time};
                            _ ->
                                {OldDevelop + 1, 1}
                        end,
                    NewEventType =
                        case lists:keyfind(NewPos, 1, EventList) of
                            {_, EventType} ->
                                EventType;
                            _ ->
                                0
                        end,
                    GuildDevelop =
                        case get_guild_develop(Id, Gid) of
                            {ok, OldGuildDevelop} ->
                                OldGuildDevelop + AddDevelop;
                            _ ->
                                0
                        end,
                    add_dungeons_develop(Id, AddDevelop, Gid),
                    NewStage = Stage#stage{pos = NewPos, develop = NewOldDevelop, status = ?monopoly_status_event},

                    case is_pid(GPid) of
                        true ->
                            notice:alert(util:fbin(?T("探索值~ts~ts"), [color:format({green, ?T("+")}), color:format({green, AddDevelop})]));
                        _ ->
                            skip
                    end,
                    NewStageList = lists:keystore(Id, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},

                    push(NewRole, 27403, {?true, <<>>, AddNum, NewPos, NewOldDevelop, NewEventType, Id, GuildDevelop}),
                    TriggerRole = role_trigger:fire(#evt_monopoly_develop{stage_id = Id, develop = GuildDevelop}, NewRole),
                    TriggerRole;
                _ ->
                    Role
            end;
        _ ->
            Role
    end;
special_final(_, _, Role) ->
    Role.

%%buff数量减一
subtraction(Type, Stage = #stage{buffs = BuffList}) ->
    NewStage =
        case lists:keyfind(Type, 1, BuffList) of
            {Type, Num, Time} when Num > 1 ->
                NewBuffList = lists:keyreplace(Type, 1, BuffList, {Type, Num - 1, Time}),
                Stage#stage{buffs = NewBuffList};
            {Type, _, _} ->
                NewBuffList = lists:keydelete(Type, 1, BuffList),
                Stage#stage{buffs = NewBuffList};
            _ ->
                Stage
        end,
    NewStage.

%%战斗事件处理
trigger_fight(Type, Stage = #stage{id = StageId, buffs = BuffList}, Role, Args) ->
    %%战斗buff
    NewSkillIds =
        case lists:keyfind(?monopoly_buff_fight, 1, BuffList) of
            {_, Num, SkillIds} when Num >= 1 ->
                SkillIds;
            _ ->
                []
        end,
    %%战斗类型
    CombatType =
        case StageId of
            1 ->
                ?COMBAT_TYPE_MONOPOLY_MAPS_ONE;
            2 ->
                ?COMBAT_TYPE_MONOPOLY_MAPS_TWO;
            3 ->
                ?COMBAT_TYPE_MONOPOLY_MAPS_THREE;
            _ ->
                ?COMBAT_TYPE_MONOPOLY_MAPS_FOUR
        end,
    %%战斗阵法
    NewFormationType =
        case lists:keyfind(1, 1, Args) of
            {_, FormationType, _} ->
                FormationType;
            _ ->
                1
        end,
    %%英雄信息
%%    PosInfo = [#formation_pos{pos = PartnerPos, id = PartnerId} || {2, PartnerPos, PartnerId} <- Args],
    PosInfo = [{PartnerPos, PartnerId} || {2, PartnerPos, PartnerId} <- Args],
    %%神器信息
    NewHallowsId =
        case lists:keyfind(3, 1, Args) of
            {_, HallowsId, _} ->
                HallowsId;
            _ ->
                0
        end,
    FormationLev = formation_lib:get_formation_lev(Role, NewFormationType),
    FightPos = formation_lib:gen_fight_pos(PosInfo, NewFormationType),
    AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
    AtkGroup = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, NewHallowsId) ++ [add_skill_buff(FO, NewSkillIds) || FO <- AtkGroup0],

    %%获得防守方信息
    {BFormationType, TarName, DefendList} = get_fight_robot(Type, Role, Stage),
    case formation:check_formation_pos_info(Role, NewFormationType, PosInfo, NewHallowsId, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            CombatArgs = #{on_role_combat_end => {?MODULE, combat_over, [{Type, StageId}]}
                ,formation => [{?COMBAT_GROUP_A, NewFormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}]
                ,target_role_name => TarName
                ,ext_args => [{is_show_panel, false}]},
            case combat_lib:start_combat(Role, CombatType, AtkGroup, [DefendList], CombatArgs) of
                {ok, _CombatPid} ->
                    SubStage = subtraction(?monopoly_buff_fight, Stage),
                    NewStage = SubStage#stage{combat_id = {0, 0, <<>>}},
                    case formation:set_sys_formation(Role, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS, NewFormationType, PosInfo, NewHallowsId) of
                        {ok, NewRole} ->
                            {fight, NewStage, NewRole};
                        _ ->
                            {fight, NewStage, Role}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法发起剧情副本战斗")}
            end
    end.

%%获得防守数据
get_fight_robot(_, Role, #stage{combat_id = {CombatType, FightId, FightName}}) when CombatType =/= 0 ->
    case CombatType of
        ?monopoly_fight_arena ->
            case role_robot:get_role(FightId) of
                {ok, Robot = #role_robot{}} ->
                    #formation_sys{pos_info = PosInfo, type = FormationType} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS),
                    BFightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    {ok, DefListTT} = role_robot:to_fight_objects(Robot, [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0 ]),
                    {FormationType, FightName, DefListTT};
                _ ->
                    #{formation := FormationType} = robot:get(Role, FightId, #{max_num => 5}),
                    FOL0 = robot:gen_fight_objects(Role, FightId, #{max_num => 5},  {1, <<>>}),
                    {FormationType, FightName, FOL0}
            end;
        _ ->
            #{formation := FormationType} = robot:get(Role, FightId, #{max_num => 5}),
            FOL0 = robot:gen_fight_objects(Role, FightId, #{max_num => 5},  {1, <<>>}),
            {FormationType, FightName, FOL0}
    end;
get_fight_robot(Type, Role = #role{id = RoleId, max_power = RoleMaxPower}, _) ->
    {MinPowerRatio, MaxPowerRatio} =
        case Type of
            ?monopoly_event_trap ->
                ?monopoly_event_trap_power;
            _ ->
                ?monopoly_event_boss_power
        end,

    MinPower = round(MinPowerRatio * RoleMaxPower / 1000),
    MaxPower = round(MaxPowerRatio * RoleMaxPower / 1000),
    case do_match_by_power(MinPower, MaxPower, RoleId) of
        {ok, ArenaId, Name} ->
            case role_robot:get_role(ArenaId) of
                {ok, Robot = #role_robot{}} ->
                    #formation_sys{pos_info = PosInfo, type = FormationType} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS),
                    BFightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    {ok, DefListTT} = role_robot:to_fight_objects(Robot, [{Pos, PId} || #formation_fight_info{pos = Pos, id = PId} <- BFightPos, PId > 0]),
                    {FormationType, Name, DefListTT};
                _ ->
                    gen_robot(Role, MinPower, MaxPower)
            end;
        _ ->
            gen_robot(Role, MinPower, MaxPower)
    end.

%%获得机器人数据
gen_robot(Role, MinPower, MaxPower) ->
    MappingPower = util:rand(MinPower, MaxPower),
    RobotId = robot_range(MappingPower),
    #{formation := FormationType} = robot:get(Role, RobotId, #{max_num => 5}),
    FOL0 = robot:gen_fight_objects(Role, RobotId, #{max_num => 5},  {1, <<>>}),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    {FormationType, Name, FOL0}.

%%得到战斗事件对方的类型 id 名字
get_fight_id_name(Type, #role{id = RoleId, max_power = RoleMaxPower}) ->
    {MinPowerRatio, MaxPowerRatio} =
        case Type of
            ?monopoly_event_trap ->
                ?monopoly_event_trap_power;
            _ ->
                ?monopoly_event_boss_power
        end,

    MinPower = round(MinPowerRatio * RoleMaxPower / 1000),
    MaxPower = round(MaxPowerRatio * RoleMaxPower / 1000),
    case do_match_by_power(MinPower, MaxPower, RoleId) of
        {ok, ArenaId, Name} ->
            {?monopoly_fight_arena, ArenaId, Name};
        _ ->
            MappingPower = util:rand(MinPower, MaxPower),
            RobotId = robot_range(MappingPower),
            Name1 = util:rand_list(random_name_data:arena_list(1)),
            Name2 = util:rand_list(random_name_data:arena_list(2)),
            Name3 = util:rand_list(random_name_data:arena_list(3)),
            Name = <<Name1/binary, Name2/binary, Name3/binary>>,
            {?monopoly_fight_robot, RobotId, Name}
    end.

%%得到战斗事件客户端信息
get_fight_client(?monopoly_fight_arena, Id, _Name, Role = #role{m_monopoly_maps = MonopolyMaps = #m_monopoly_maps{stage_list = StageList}}, Type, Stage = #stage{id = StageId}) ->
    case arena_lib:get_role(Id) of
        {ok, #arena_role{id = {Rid, SrvId}, name = ArenaName, lev = Lev, face = Face, power = Power}} ->
            case role_robot:get_role(Id) of
                {ok, Robot = #role_robot{partners = Partners}} ->
                    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_MONOPOLY_MAPS),
                    Fun = fun(#formation_pos{pos = Pos, id = PId}) ->
                        #partner{bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} = lists:keyfind(PId, #partner.id, Partners),
                        {Pos, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]}
                          end,
                    PList = [Fun(I) || I <- PosInfo],
                    {{StageId, Rid, SrvId, ArenaName, Face, Lev, Power, PList}, Role};
                _ ->
                    {FightType, FightId, FightName} = get_fight_id_name(Type, Role),
                    NewStage = Stage#stage{combat_id = {FightType, FightId, FightName}},
                    NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
                    NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
                    NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
                    get_fight_client(FightType, FightId, FightName, NewRole, Type, NewStage)
            end;
        _ ->
            {FightType, FightId, FightName} = get_fight_id_name(Type, Role),
            NewStage = Stage#stage{combat_id = {FightType, FightId, FightName}},
            NewStageList = lists:keyreplace(StageId, #stage.id, StageList, NewStage),
            NewMonopolyMaps = MonopolyMaps#m_monopoly_maps{stage_list = NewStageList},
            NewRole = Role#role{m_monopoly_maps = NewMonopolyMaps},
            get_fight_client(FightType, FightId, FightName, NewRole, Type, NewStage)
    end;
get_fight_client(_, Id, Name, Role, _, #stage{id = StageId}) ->
    #{partners := Partners, lev := Lev, face := Face} = robot:get(Role, Id, #{max_num => 5}),
    Power = lists:sum([PPower || #partner{power = PPower} <- Partners]),
    PList = [{Pid, Bid, PLev, Star, [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}]} || #partner{id = Pid, bid = Bid, use_skin = UseSkin, lev = PLev, star = Star} <- Partners],
    {{StageId, 0, <<>>, Name, Face, Lev, Power, PList}, Role}.

%% 机器人匹配容错处理
robot_range(Power) ->
    NewRobotIds =
    case expedition_data:new_robot({1, 6, Power}) of
        {RobotIds, _} ->
            RobotIds;
        _ ->
            case expedition_data:new_robot({1, 1, 999999}) of
                {RobotIds, _} ->
                    RobotIds;
                _ ->
                    [{20000,100}]
            end
    end,
    {RobotId, _} = util:rand_list(NewRobotIds, 2),
    RobotId.

%%获得竞技场机器人数据
do_match_by_power(MinPower, MaxPower, RoleId) ->
    Fun = ets:fun2ms(fun(R = #arena_role{power = Power}) when Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_role, Fun, 10) of
        {L1, _}  -> %% 根据条件搜索
            case [{ArenaId, ArenaName} || #arena_role{id = ArenaId, name = ArenaName} <- L1, ArenaId =/= RoleId] of
                L2 = [_ | _] ->
                    case util:rand_list(L2) of
                        {Id, Name} when is_tuple(Id) ->
                            {ok, Id, Name};
                        _ ->
                            false
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%给圣夜奇境Boss加探索度
add_dungeons_develop(Id, AddDevelop, Gid) ->
   monopoly_dungeons:info(Gid, {add_develop, Id, AddDevelop}),
   ok.

%%给圣夜奇境Boss加buff
add_monopoly_dungeons_buff(AddBuffList, #role{guild_bag = #guild_bag{id = Gid}, pid = Pid}) ->
    monopoly_dungeons:info(Gid, {buff, AddBuffList, Pid}),
    ok.

%%加战斗Buff
add_skill_buff(FO = #fight_object{passive_skills = PassiveSkills}, NewSkillIds) ->
    AddPassiveSkills = [skill_data:get_skill(AddSkillId) || AddSkillId <- NewSkillIds, is_integer(AddSkillId)],
    FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills}.

%%获得随机Buff奖励
get_buff_reward([], _, RewardList) ->
    RewardList;
get_buff_reward([{Atom, _} | Rest], BuffReward, RewardList) ->
    case lists:keyfind(Atom, 1, BuffReward) of
        {_, Id, Num} ->
            get_buff_reward(Rest, BuffReward, [{Id, Num} | RewardList]);
        _ ->
            get_buff_reward(Atom, BuffReward, RewardList)
    end;
get_buff_reward(_, _, RewardList) ->
    RewardList.

%%获得随机Buff
rand_buff_list(Num, _, AddBuffList) when Num < 1 ->
    AddBuffList;
rand_buff_list(Num, BuffList, AddBuffList) ->
    case util:rand_list(BuffList, 3) of
        {BuffType, Val, _} ->
            rand_buff_list(Num - 1, BuffList, [{BuffType, Val} | AddBuffList]);
        _ ->
            rand_buff_list(Num - 1, BuffList, AddBuffList)
    end.

%%获得公会探索值
get_guild_develop(Id, Gid) ->
    case monopoly_dungeons:get_monopoly_dungeons(Gid) of
        #monopoly_dungeons{stage_list = StageList} ->
            case lists:keyfind(Id, #dungeons_stage.id, StageList) of
                #dungeons_stage{develop = Develop} ->
                    {ok, Develop};
                _ ->
                    {false, 0}
            end;
        _ ->
            {false, 0}
    end.

%%%%获得活动状态
%%get_monopoly_status() ->
%%    {SY, SM, SD} = erlang:date(),
%%    [{StartM, StartD, StartH, StartMin, StartS}, {EndM, EndD, EndH, EndMin, EndS}] = ?monopoly_maps_time,
%%    StartUnixTime = date:datetime_to_seconds({SY, StartM, StartD, StartH, StartMin, StartS}),
%%    EndUnixTime = date:datetime_to_seconds({SY, EndM, EndD, EndH, EndMin, EndS}),
%%    Now = date:unixtime(),
%%    case Now >= StartUnixTime andalso Now =< EndUnixTime of
%%        %%在活动期间
%%        true ->
%%            ?true;
%%        %%不在活动期间 但活动未开始 且在当天开启
%%        _ when Now < StartUnixTime, SM =:= StartM, SD =:= StartD ->
%%            LastTime = StartUnixTime - Now,
%%            {?false, LastTime};
%%        %%不在活动期间
%%        _ ->
%%            ?false
%%    end.