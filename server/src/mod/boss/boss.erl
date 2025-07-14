%%----------------------------------------------------
%% 个人BOSS逻辑处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(boss).
-export([
    init/0
    ,five_flush/1
    ,push_boss/1
    ,combat/2
    ,combat_over/4
    ,auto/2
]).
-include("common.hrl").
-include("role.hrl").
-include("boss.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("gain.hrl").
-include("vip.hrl").
-include("charge.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% @doc 数据初始化
-spec init() -> #m_boss{}.
init() -> #m_boss{world_can_num = boss_data:get_const(limit_time)}.

%% @doc 5点更新处理
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role = #role{m_boss = MBoss = #m_boss{boss_list = BossList}}) ->
    NewBossList = [B#boss{status = ?false} || B = #boss{id = Id} <- BossList, lists:member(Id, boss_data:list_boss())],
    NRole = Role#role{m_boss = MBoss#m_boss{boss_list = NewBossList, world_buy_num = 0, world_had_num = 0, extra_boss = []}},
    push_boss(NRole),
    {ok, NRole}.

%% @doc 推送个人BOSS信息
-spec push_boss(#role{}) -> ok.
push_boss(Role) ->
    CliList = boss_to_cli_(boss_data:list_boss(), Role, []),
    ExtList = ext_to_cli_([?extra_boss_month_card1, ?extra_boss_month_card2], Role, []),
    sys_conn:pack_send(20500, {CliList, ExtList}),
    ok.
boss_to_cli_([], _Role, L) ->
    L;
boss_to_cli_([BossId | T], Role = #role{lev = Lev, m_boss = #m_boss{boss_list = BossList}, m_vip = #m_vip{lev = VipLev}}, L) ->
    #boss_data{lev = NeedLev, hook_lose = HookLose, month_boss_tag = MonthBossTag} = boss_data:get_boss(BossId),
    SkipVipLev = boss_data:get_const(skip_vip_lev),
    DayNum = var:get_list_val(Role, five, ?var_day_five_boss_hook, BossId),
    case lists:keyfind(BossId, #boss.id, BossList) of
        #boss{} when MonthBossTag > 0 andalso NeedLev =/= Lev ->
            boss_to_cli_(T, Role, L);

        #boss{status = ?true} when DayNum =:= 0 andalso HookLose =/= [] ->
            boss_to_cli_(T, Role, [{BossId, 3, 1} | L]);
        #boss{status = ?true} ->
            boss_to_cli_(T, Role, [{BossId, 2, 1} | L]);
        #boss{} when VipLev >= SkipVipLev ->
            boss_to_cli_(T, Role, [{BossId, 1, 1} | L]);
        #boss{} when Lev >= NeedLev ->
            boss_to_cli_(T, Role, [{BossId, 0, 1} | L]);
        _ when Lev >= NeedLev andalso MonthBossTag == 0 ->
            boss_to_cli_(T, Role, [{BossId, 0, 0} | L]);
        _ when Lev == NeedLev ->
            boss_to_cli_(T, Role, [{BossId, 0, 0} | L]);
        _ ->
            boss_to_cli_(T, Role, L)
    end.

ext_to_cli_([], _Role, L) ->
    L;
ext_to_cli_([ExtId | T], Role = #role{lev = Lev, m_boss = #m_boss{boss_list = BossList, extra_boss = ExtraList}, m_vip = #m_vip{lev = VipLev}}, L) ->
    SkipVipLev = boss_data:get_const(skip_vip_lev),
    case boss_data:month_boss({ExtId, Lev}) of
        undefined -> ext_to_cli_(T, Role, L);
        BossId ->
            #boss_data{hook_lose = HookLose} = boss_data:get_boss(BossId),
            case lists:keyfind(ExtId, 1, ExtraList) of
                {_, 1} when HookLose =/= [] ->
                    ext_to_cli_(T, Role, [{ExtId, 3} | L]);
                {_, N} when N > 0 ->
                    ext_to_cli_(T, Role, [{ExtId, 2} | L]);
                _ when VipLev >= SkipVipLev ->
                    SkipStatus = case lists:keyfind(BossId, #boss.id, BossList) of
                                     #boss{win = Num} when Num >= 0 ->
                                         {ExtId, 1};
                                     _ ->
                                         {ExtId, 0}
                                 end,
                    ext_to_cli_(T, Role, [SkipStatus | L]);
                _ ->
                    ext_to_cli_(T, Role, [{ExtId, 0} | L])
            end
    end.

%% @doc 扫荡个人BOSS
-spec auto(#role{}, BOSSID::pos_integer()) -> {false, binary()} | {ok, #role{}}.
auto(Role = #role{lev = Lev, m_boss = MBoss = #m_boss{boss_list = BossList, extra_boss = ExtraList}, m_vip = #m_vip{lev = VipLev}}, BossId) ->
    SkipVipLev = boss_data:get_const(skip_vip_lev),
    DayNum = var:get_list_val(Role, five, ?var_day_five_boss_hook, BossId),
    case lists:keyfind(BossId, #boss.id, BossList) of 
        #boss{status = ?true} when DayNum > 0 ->
            {false, ?T("今天已挑战过该Boss了")};
        #boss{status = ?false} when SkipVipLev > VipLev ->
            {false, util:fbin(?T("需要VIP~w以上才可扫荡"), [SkipVipLev])};
        Boss = #boss{win = Num, status = ?false} when Num > 0 ->
            #boss_data{base_items = BaseItems, drop_ids = DropIds, name = BossName, month_boss_tag = MonthType, lev = NeedLev} = boss_data:get_boss(BossId),
            case MonthType =/= 0 andalso (Lev =/= NeedLev orelse list_util:keyfind(MonthType, ExtraList, 0) =/= 0) of
                true ->
                    {false, ?T("无法扫荡该Boss")};
                _ ->
                    
                    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
                    AllItems = item_lib:merge(DropItems, BaseItems),
                    GL = format:val_to_gain(AllItems, boss_auto),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NExtraBoss = util:if_true(MonthType =:= 0, ExtraList, lists:keystore(MonthType, 1, ExtraList, {MonthType, 1})),
                            NRole = Role1#role{m_boss = MBoss#m_boss{boss_list = lists:keyreplace(BossId, #boss.id, BossList, Boss#boss{status = ?true}), extra_boss = NExtraBoss}},
                            NewRole = role_trigger:fire(#evt_boss_fight{}, NRole),
                            log:log_gain(GL, Role, NewRole, ?log_boss, util:fbin("扫荡BOSS:~w", [BossId])),
                            push_boss(NewRole),
                            log:save(join, {NewRole, ?LS("个人BOSS"), BossName}),
                            drop_lib:drop_notice(NoticeMsg),
                            {ok, NewRole}
                    end
            end;
        Boss = #boss{win = Num, status = ?true} when Num > 0 andalso DayNum =:= 0 ->
            #boss_data{base_items = BaseItems, drop_ids = DropIds, name = BossName, month_boss_tag = MonthType, lev = NeedLev, hook_lose = HookLose} = boss_data:get_boss(BossId),
            MonthDayNum = list_util:keyfind(MonthType, ExtraList, 0),
            case MonthType =/= 0 andalso (Lev =/= NeedLev orelse MonthDayNum =/= 0) of
                %% true ->
                %%     {false, ?T("无法扫荡该Boss")};
                _ when MonthDayNum >= 2 ->
                    {false, ?T("今天已扫荡过该BOSS")};
                _ when HookLose =:= [] ->
                    {false, ?T("无法继续扫荡该Boss")};
                _ ->
                    Loss = format:val_to_loss(HookLose, boss_auto),
                    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
                    AllItems = item_lib:merge(DropItems, BaseItems),
                    GL = format:val_to_gain(AllItems, boss_auto),
                    AllGL = Loss ++ GL,
                    case role_gain:do_notice(Role, AllGL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NExtraBoss = util:if_true(MonthType =:= 0, ExtraList, lists:keystore(MonthType, 1, ExtraList, {MonthType, MonthDayNum + 1})),
                            Role2 = Role1#role{m_boss = MBoss#m_boss{boss_list = lists:keyreplace(BossId, #boss.id, BossList, Boss#boss{status = ?true}), extra_boss = NExtraBoss}},
                            NRole = var:set_list_val(Role2, five, ?var_day_five_boss_hook, BossId, DayNum + 1),
                            NewRole = role_trigger:fire(#evt_boss_fight{}, NRole),
                            log:log_gain(AllGL, Role, NewRole, ?log_boss, util:fbin("扫荡BOSS:~w", [BossId])),
                            push_boss(NewRole),
                            log:save(join, {NewRole, ?LS("个人BOSS"), BossName}),
                            drop_lib:drop_notice(NoticeMsg),
                            {ok, NewRole}
                    end
            end;
        _ ->
            case boss_data:get_boss(BossId) of 
                #boss_data{month_boss_tag = Tag} when Tag =/= 0 ->
                    L1 = [boss_data:get_boss(Id) || #boss{id = Id, status = ?true} <- BossList],
                    case [Id || #boss_data{id = Id, month_boss_tag = Tag1} <- L1, Tag =:= Tag1] of 
                        Ids = [_ | _] -> auto(Role, lists:max(Ids));
                        _ -> 
                            {false, ?T("Boss未通关")}
                    end;
                _ ->
                    {false, ?T("Boss未通关")}
            end
    end.

%% @doc 挑战个人BOSS
-spec combat(#role{}, BOSSID::pos_integer()) -> {false, binary()} | {ok, #role{}}.
combat(Role = #role{lev = Lev, m_boss = #m_boss{boss_list = BossList}}, BossId) ->
    case lists:keyfind(BossId, #boss.id, BossList) of 
        #boss{status = ?true} ->
            {false, ?T("今天已挑战过该Boss了")};
        _ ->
            case boss_data:get_boss(BossId) of  
                #boss_data{lev = NeedLev} when NeedLev > Lev ->
                    {false, ?T("等级不足")};
                Data = #boss_data{} ->
                    case check_month_card(Role, Data) of 
                        true ->
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{BossId}]}, ext_args => [{cli_ext_args, [BossId]}, {is_show_panel, false}]},
                            case combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_BOSS, BossId, Args) of
                                {false, Reason} -> 
                                    {false, Reason};
                                {ok, _ComPid} ->
                                    NewRole = role_trigger:fire(#evt_boss_fight{}, Role),
                                    {ok, NewRole}
                            end;
                        {false, Reason} ->
                            {false, Reason}
                    end;
                _ ->
                    {false, ?T("Boss配置数据不存在")}
            end
    end.
check_month_card(Role = #role{lev = Lev, m_boss = #m_boss{extra_boss = ExtraBoss}}, #boss_data{lev = NeedLev, month_boss_tag = 1}) ->
    case Lev =:= NeedLev of
        true ->
            case lists:keyfind(?extra_boss_month_card1, 1, ExtraBoss) of
                {_, N} when N >= 1 ->
                    {false, ?T("今天已挑战过该Boss了")};
                _ ->
                    case month_card:is_activate(Role, ?charge_id_month_card1) of
                        true -> true;
                        _ -> {false, ?T("需要先开通荣耀月卡")}
                    end
            end;
        _ ->
            {false, ?T("等级不足")}
    end;
check_month_card(Role = #role{lev = Lev, m_boss = #m_boss{extra_boss = ExtraBoss}}, #boss_data{lev = NeedLev, month_boss_tag = 2}) ->
    case Lev =:= NeedLev of
        true ->
            case lists:keyfind(?extra_boss_month_card2, 1, ExtraBoss) of
                {_, N} when N >= 1 ->
                    {false, ?T("今天已挑战过该Boss了")};
                _ ->
                    case month_card:is_activate(Role, ?charge_id_month_card2) of
                        true -> true;
                        _ -> {false, ?T("需要先开通至尊月卡")}
                    end
            end;
        _ ->
            {false, ?T("等级不足")}
    end;
check_month_card(_Role, _) ->
    true.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{m_boss = MBoss = #m_boss{boss_list = BossList, extra_boss = ExtraBoss}}, #combat_result{result = Result = ?COMBAT_RESULT_WIN}, _Combat, {BossId}) ->
    case list_util:keyfind(BossId, #boss.id, BossList, #boss{id = BossId}) of 
        #boss{status = ?true} ->
            ok;
        Boss = #boss{win = Win} ->
            #boss_data{base_items = BaseItemsL, drop_ids = DropIds, name = BossName, month_boss_tag = MonthBossTag, first_items = FirstItemsL} = boss_data:get_boss(BossId),
            {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
            FirstItems = util:if_true(Win =:= 0, FirstItemsL, []),
            BaseItems = item_lib:merge(DropItems, BaseItemsL),
            AllItems = item_lib:merge(FirstItems, BaseItems),
            NExtraBoss = case MonthBossTag =:= 0 of
                true ->
                    ExtraBoss;
                _ ->
                    lists:keystore(MonthBossTag, 1, ExtraBoss, {MonthBossTag, 1})
            end,
            Role1 = Role#role{m_boss = MBoss#m_boss{boss_list = lists:keystore(BossId, #boss.id, BossList, Boss#boss{win = Win + 1, status = ?true}), extra_boss = NExtraBoss}},
            %% {ok, NRole, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, AllItems, ?log_boss, util:fbin("挑战BOSS=~w", [BossId])),
            GL = format:val_to_gain(AllItems, boss),
            {ok, Role2, _GainOpt} = role_gain:do_mail(Role1, GL, ?T("个人Boss挑战奖励补发"), color:msg(?T("尊敬的玩家，您在历练殿挑战~ts时装备背包已满。请收下本次挑战奖励"), [{green, BossName}]), ?mail_remark_world_boss),
            NRole = role_trigger:fire(#evt_boss_fight_result{result = Result, boss_id = BossId}, Role2),
            log:log_gain(GL, Role, NRole, ?log_boss, util:fbin("挑战个人BOSS:~w", [BossId])),
            %% ?DEBUG("[~ts]Boss掉落drop:~w > ~w", [Role#role.name, AllItems, RewardItems]),
            role:pack_send(Role, 20542, {?COMBAT_RESULT_WIN, gen_cli_items(FirstItems, []), gen_cli_items(BaseItems, [])}),
            push_boss(NRole),
            log:save(join, {NRole, ?LS("个人BOSS"), BossName}),
            drop_lib:drop_notice(NoticeMsg),
            {ok, NRole}
    end;
combat_over(Role, _CombatResult, _Combat, _Args) ->
    role:pack_send(Role, 20542, {?COMBAT_RESULT_LOSE, [], []}),
    ok.

%% @doc 生成20542协议道具格式
gen_cli_items([], Acc) -> Acc;
gen_cli_items([{Bid, Num} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, Num} | Acc]);
gen_cli_items([{Bid, _Bind, Num} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, Num} | Acc]);
gen_cli_items([{Bid, _Bind, Num, _Id, _MoveTo} | Rest], Acc) ->
    gen_cli_items(Rest, [{Bid, Num} | Acc]);
gen_cli_items([I | Rest], Acc) ->
    gen_cli_items(Rest, [I | Acc]).
