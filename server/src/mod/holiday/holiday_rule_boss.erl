%%----------------------------------------------------
% 活动BOSS
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(holiday_rule_boss).
-export([
    qry/2
    ,take/4
    ,zero_flush/2
    ,combat_over/4
    ,combat_over_apply/1
]).
-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("dungeon.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("unit.hrl").

%% @doc 查询活动数据
-spec qry(#holiday{}, #role{}) -> {error, bitstring()} | tuple().
qry(#holiday{tbid = ?hd_3001_func_boss, camp_id = CampId, bid = Bid, end_time = EndTime, reward = Reward, cli_reward = CliReward, item_effect = ItemEff}, Role) ->
    Now = date:unixtime(),
    Num = holiday_lib:get_tv_val(CampId, Bid, Role),
    BossList = sys_env:get({holiday_boss, CampId}, []),
    Fun =
        fun({Aim, BossId, ICon, _BaseItems, _DropIds, Items, AimStr, RecommendPower}) ->
                Status = 
                if 
                    Num >= Aim -> ?holiday_status_after;
                    true -> ?holiday_status_not 
                end,
                Boss = maps_util:keyfind(BossList, num, Aim, #{}),
                MinPower = maps:get(power, Boss, 0),
                ReplayId = maps:get(replay_id, Boss, 0),
                AimArgs = [
                           {?holiday_ext_boss_id, BossId, <<>>}
                           ,{?holiday_ext_boss_icon, ICon, <<>>}
                           ,{?holiday_ext_boss_min_power, MinPower, <<>>}
                           ,{?holiday_ext_boss_replayid, ReplayId, <<>>}
                           ,{?holiday_ext_boss_recommend_power, RecommendPower, <<>>}
                          ],
                {Aim, ?l2b(AimStr), Status, holiday_lib:to_client_item(Items), AimArgs};
            (I) ->
                ?ERR("活动[~w]奖励格式非法:~w", [Bid, I]),
                {0, <<>>, 0, [], []}
        end,
    RewardData = [Fun(I) || I <- Reward],
    RankList = [],
    {max(0, EndTime - Now), Num, RewardData, ItemEff, [], CliReward, RankList};
qry(#holiday{bid = Bid}, Role) ->
    ?ERR("[~ts]查询未处理的活动[Bid:~w]", [Role#role.name, Bid]),
    {error, not_found}.

%% @doc 领取奖励
-spec take(#holiday{}, #role{}, pos_integer(), pos_integer()) -> {error, bitstring()} | {ok, bitstring(), #role{}}.
take(Holiday = #holiday{tbid = ?hd_3001_func_boss, camp_id = CampId, bid = Bid, reward = Reward}, Role = #role{power = Power}, Aim, _Arg) ->
    Num = holiday_lib:get_tv_val(CampId, Bid, Role),
    case lists:keyfind(Aim, 1, Reward) of  
        false ->
            {error, ?T("BOSS信息不存在")};
        _ when Num >= Aim ->
            {error, ?T("Boss已通关")};
        Item = {Aim, BossId, _ICon, _BaseItems, _DropIds, _Items, _AimStr, RecommendPower} when Num + 1 =:= Aim ->
            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
            Args = #{on_role_combat_end => {?MODULE, combat_over, [{CampId, Bid, Item, Power, ExpireSec}]}, attack_power => Power, defend_power => RecommendPower},
            case combat_lib:start_mon_combat(Role, ?COMBAT_TYPE_HOLIDAY_BOSS, BossId, Args) of
                {false, Reason} -> 
                    {error, Reason};
                {ok, _ComPid} ->
                    {ok, <<>>, Role}
            end;
        _ ->
            {error, ?T("需要先通关前置BOSS")} 
    end;
take(#holiday{bid = Bid}, Role, Aim, Arg) ->
    ?ERR("[~ts]无法领取奖励[Bid:~w][Aim:~w][Arg:~w]", [Role#role.name, Bid, Aim, Arg]),
    {error, <<>>}.

%% @doc 零点更新
-spec zero_flush(#role{}, #holiday{}) -> #role{}.
zero_flush(Role, _Holiday) ->
    Role.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{id = RoleId, name = RName, face_id = Face, lev = Lev}, #combat_result{result = ?COMBAT_RESULT_WIN, replay_id = ReplayId}, _Combat, {CampId, Bid, {Aim, BossId, ICon, BaseItems, DropIds, _ShowItems, _AimStr, _RecommendPower}, Power, ExpireSec}) ->
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
    #unit_data{name = BossName} = unit_data:get(BossId),
    AllItems = item_lib:merge(DropItems, BaseItems),
    GL = format:val_to_gain(AllItems, boss),
    {ok, Role2, _GainOpt} = role_gain:do_mail(Role, GL, ?T("活动Boss挑战奖励补发"), color:msg(?T("尊敬的玩家，您在挑战~ts时装备背包已满。请收下本次挑战奖励"), [{green, BossName}]), ?mail_remark_default),
    drop_lib:drop_notice(NoticeMsg),
    log:save(join, {Role2, ?LS("活动BOSS"), util:fbin(?LS("BOSS_~w"), [Aim])}),
    log:log_gain(GL, Role, Role2, ?log_holiday_boss, util:fbin("挑战活动BOSS:~w,~w,~w,~w", [CampId,Bid,Aim,BossId])),
    Log = #{campid => CampId, bid => Bid, num => Aim, power => Power, replay_id => ReplayId, id => RoleId, name => RName, face => Face, lev => Lev},
    holiday_mgr:apply({?MODULE, combat_over_apply, [Log]}),
    NRole = holiday_lib:set_tv_val(CampId, Role2, Aim, ExpireSec),
    holiday:push_bid_can_reward(NRole, Bid),
    holiday_lib:push_holiday_one(NRole, Bid),
    if 
        Aim >= 10 ->
            NoticeMsg2 = color:msg(?T("难以置信！~ts竟通过了<div fontcolor=#d95014>“火凤降临”第~ts关</div>，获得了超强<div fontcolor=#d95014>SS英雄菲尼克斯</div>的追随！~ts"), [Role, {binary, Aim}, {href, {?click_type_holiday_boss, green, [], ?T("【前往参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg2);
        Aim >= 2 ->
            NoticeMsg2 = color:msg(?T("~ts通过<div fontcolor=#d95014>“火凤降临”第~ts关</div>后，成功获得橙色装备~ts，至此实力大增！~ts"), [Role, {binary, Aim}, {item, {ICon, 1}}, {href, {?click_type_holiday_boss, green, [], ?T("【前往参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg2);
        true -> pass 
    end,
    {ok, NRole, AllItems};
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ok.

%% @doc 战斗结束管理进程处理
-spec combat_over_apply(#{}) -> ok.
combat_over_apply(Log = #{replay_id := ReplayId, campid := CampId, num := Num, power := Power}) ->
    BossList = sys_env:get({holiday_boss, CampId}, []),
    case maps_util:keyfind(BossList, num, Num) of 
        false ->
            combat_replay_mgr:acc_replay_reference(ReplayId),
            NewBossList = [Log | BossList],
            sys_env:save({holiday_boss, CampId}, NewBossList);
        {ok, #{power := Power1, replay_id := ReplayId1}} when Power < Power1 ->
            combat_replay_mgr:acc_replay_reference(ReplayId),
            combat_replay_mgr:dec_replay_reference(ReplayId1),
            NewBossList = [Log | maps_util:keydelete(BossList, num, Num)],
            sys_env:save({holiday_boss, CampId}, NewBossList);
        _ ->
            pass 
    end.
