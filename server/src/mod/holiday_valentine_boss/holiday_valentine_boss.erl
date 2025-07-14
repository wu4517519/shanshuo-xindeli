%%----------------------------------------------------
%% 运营活动_女神试炼
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(holiday_valentine_boss).
-export([
    init/0
    ,zero_flush/1
    ,push/2
    ,combat/5
    ,combat_over/4
    ,can_skip_combat/1
    ,buy_time/1
    ,push/3
    ,reset_time/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_valentine_boss.hrl").
-include("holiday.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("partner.hrl").
-include("trigger.hrl").

%% gm加次数
reset_time(Role = #role{m_holiday_valentine_boss = MHValentineBoss}) ->
    NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{times = 2, buy_times = 0},
    NewRole = Role#role{m_holiday_valentine_boss = NewMHValentineBoss},
    push(NewRole, 28800),
    {ok, NewRole}.

%% @doc 初始化结构
init() ->
    #m_holiday_valentine_boss{}.

%% @doc 推送相关协议
push(Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{camp_id = RoleCampId, id = Id, times = Times, buy_times = BuyTimes}}, Code = 28800) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3050_func_valentine_boss, ?hd_93050_func_valentine_boss, ?hd_993050_func_valentine_boss]) of
        #holiday{camp_id = RoleCampId} ->
            case holiday_valentine_boss_data:get_time(Id) of
                {_FreeTime, CanBuyTime} ->
                    sys_conn:pack_send(Code, {Id, Times, CanBuyTime - BuyTimes});
                _ ->
                    sys_conn:pack_send(Code, {Id, Times, 0})
            end;
        _ ->
            skip
    end,
    ok;
push(#role{}, Code) ->
    ?ERR("运营活动_女神试炼协议请求错误，协议号:~w",[Code]),
    ok.

%% @doc 推送相关协议
push(#role{}, Code = 28802, Data) ->
    sys_conn:pack_send(Code, Data);
push(#role{}, Code, _Data) ->
    ?ERR("运营活动_女神试炼协议请求错误，协议号:~w",[Code]),
    ok.


%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{id = RoleId, m_holiday_valentine_boss = MHValentineBoss = #m_holiday_valentine_boss{
    camp_id = RoleCampId, id = Id, update_unixtime = UpdateUnixTime, buy_times = OldBuyTime, times = OldTimes}}) ->
    Now = date:unixtime(),
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3050_func_valentine_boss, ?hd_93050_func_valentine_boss, ?hd_993050_func_valentine_boss]) of
            #holiday{camp_id = RoleCampId} ->
                case get_now_id_time(RoleCampId) of
                    {Id, Time} ->
                        NewMHValentineBoss =
                            case date:day_diff(Now, UpdateUnixTime) > 0 of
                                true ->
                                    MHValentineBoss1  = MHValentineBoss#m_holiday_valentine_boss{times = Time, buy_times = 0, update_unixtime = Now},
                                    MHValentineBoss1;
                                _ ->
                                    MHValentineBoss
                            end,
                        Role#role{m_holiday_valentine_boss = NewMHValentineBoss};
                    {NewId, Time} ->
                        NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{id = NewId, times = Time, buy_times = 0, update_unixtime = Now},
                        Role#role{m_holiday_valentine_boss = NewMHValentineBoss};
                    _ ->
                        ?ERR("玩家:~ts id:~w运营活动_女神试炼数据异常，活动id:~w", [Role#role.name, RoleId, Id]),
                        Role
                end;
            #holiday{camp_id = NewCampId} ->
                case get_now_id_time(NewCampId) of
                    {NewId, Time} ->
                        NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{camp_id = NewCampId, id = NewId, times = Time, buy_times = 0, update_unixtime = Now,
                            save_list = [RoleCampId, Id, OldTimes, OldBuyTime, UpdateUnixTime]},
                        Role#role{m_holiday_valentine_boss = NewMHValentineBoss};
                    _ ->
                        ?ERR("玩家:~ts id:~w运营活动_女神试炼数据异常，活动id:~w", [Role#role.name, RoleId, Id]),
                        Role
                end;
            _ ->
                NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{camp_id = 0, id = 0, times = 0, buy_times = 0, update_unixtime = 0,
                    save_list = [RoleCampId, Id, OldTimes, OldBuyTime, UpdateUnixTime]},
                Role#role{m_holiday_valentine_boss = NewMHValentineBoss}
        end,
    push(NewRole, 28800),
    {ok, NewRole}.

%% @doc 发起挑战
-spec combat(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, string()}.
combat(Role = #role{m_holiday_valentine_boss = MHValentineBoss = #m_holiday_valentine_boss{times = OldTime}}, Id, FormationType, PosInfo, HallowId) ->
    case check_cond([holiday, time, formation, defend], Role, #{id => Id, formation => FormationType, pos_info => PosInfo, hallows_id => HallowId}) of
        {ok, DefendList, BFormationType, BFormationLev, TarName} ->
            CombatType = ?COMBAT_TYPE_VALENTINE_BOSS,
            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_VALENTINE_BOSS) ++ hallows_lib:gen_fight_object(Role, HallowId) ++ AtkGroup0,
            Args = #{
                on_role_combat_end => {?MODULE, combat_over, [Id]}
                ,ext_args => [{is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                ,target_role_name => TarName
            },
            case combat_lib:start_combat(Role, CombatType, AtkGroup, [DefendList], Args) of
                {ok, _CombatPid} ->
                    NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{times = max(0, OldTime - 1)},
                    Role1 = Role#role{m_holiday_valentine_boss = NewMHValentineBoss},
                    push(Role1, 28800),
                    Role2 = role_trigger:fire(#evt_valentine_boss{}, Role1),
                    case formation:set_sys_formation(Role2, ?FORMATION_SYS_TYPE_VALENTINE_BOSS, FormationType, PosInfo, HallowId) of
                        {ok, NewRole} ->
                            {ok, NewRole};
                        _ ->
                            {ok, Role2}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法发起战斗")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}, #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, Id) ->
    %%获得战斗伤害数据
    BestPartnerId =
        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
            _ -> 0
        end,
    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
        case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
            #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                {BestPartnerId, Bid, Lev, Star, UseSkin};
            _ ->
                {BestPartnerId, 0, 0, 0, 0}
        end,


    log:save(join, {Role, ?LS("运营活动"), ?LS("运营活动_女神试炼"), 1, 0, util:fbin(?LS("伤害~w, id~w"), [Dps, Id])}),
    %%执行奖励
    case holiday_valentine_boss_data:get_reward({Id, Dps}) of
        {DropIdList, BeReward} ->
            RewardList =
                case drop_lib:common_drop2(Role, DropIdList) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, Val} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            AllReward = RewardList ++ BeReward,
            %%推送战斗伤害情况
            push(Role, 28802, {Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, AllReward}),
            Gain = format:val_to_gain(AllReward, holiday_valentine_boss),
            case role_gain:do(Role, Gain) of
                {ok, GainRole} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("运营活动_女神试炼"), ?LS("运营活动_女神试炼")),
                    {ok, GainRole};
                _ ->
                    ?ERR("运营活动_女神试炼奖励失败玩家:~ts id:~w, 活动唯一id:~w", [Role#role.name, Role#role.id, Id]),
                    {ok, Role}
            end;
        _ ->
            ?ERR("运营活动_女神试炼奖励失败玩家:~ts id:~w, 活动唯一id:~w Dps:~w", [Role#role.name, Role#role.id, Id, Dps]),
            {ok, Role}
    end.


%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{m_holiday_valentine_boss = #m_holiday_valentine_boss{times = Time, buy_times = BuyTime, id = Id}}) ->
    case holiday_valentine_boss_data:get_time(Id) of
        {FreeTime, _CanBuyTime} ->
            AllTime = BuyTime + FreeTime,
            case (Time + 1) < AllTime of
                true ->
                    true;
                _ ->
                    {false, ?T("至少需要挑战过一次才可以跳过战斗")}

            end;
        _ ->
            {false, ?T("该战斗不可跳过")}
    end.

%% @doc 购买挑战次数
-spec buy_time(#role{}) -> {ok, #role{}} | {false, string()}.
buy_time(Role) ->
    case check_buy_cond([holiday, time], Role, #{}) of
        {ok, Loss} ->
            NewLossList = format:val_to_loss(Loss, holiday_valentine_boss),
            case role_gain:do(Role, NewLossList) of
                {ok, LossRole = #role{m_holiday_valentine_boss = MHValentineBoss = #m_holiday_valentine_boss{buy_times = BuyTime, times = Time}}} ->
                    NewMHValentineBoss = MHValentineBoss#m_holiday_valentine_boss{buy_times = BuyTime + 1, times = Time + 1},
                    NewRole = LossRole#role{m_holiday_valentine_boss = NewMHValentineBoss},
                    log:log_gain(NewLossList, Role, NewRole, ?LS("运营活动_女神试炼"), ?LS("运营活动_女神试炼")),
                    push(NewRole, 28800),
                    {ok, NewRole};
                _ ->
                    {false, ?T("购买资产不足")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 得到对应的活动唯一id和免费挑战次数
get_now_id_time(CampId) ->
    Now = date:unixtime(),
    case [{DataId, DataTime} || {DataCampId, DataStartTime, DataEndTime, DataId, DataTime} <- holiday_valentine_boss_data:get_all_id_time(),
        DataCampId =:= CampId, Now >= date:datetime_to_seconds(DataStartTime), date:datetime_to_seconds(DataEndTime) >= Now] of
        [{Id, Time} | _Rest] ->
            {Id, Time};
        _ ->
            false
    end.

%%战斗前检查
check_cond([], _Role, _Arg = #{defendlist := DefendList, b_formation_type := BFormationType, b_formation_lev := BFormationLev, tarname := TarName}) ->
    {ok, DefendList, BFormationType, BFormationLev, TarName};
check_cond([holiday | Rest], Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{camp_id = CampId, id = RoleBossId}}, Arg = #{id := Id}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3050_func_valentine_boss, ?hd_93050_func_valentine_boss, ?hd_993050_func_valentine_boss]) of
        #holiday{camp_id = CampId} ->
            case get_now_id_time(CampId) of
                {NowId, _Time} when NowId =:= RoleBossId andalso NowId =:= Id ->
                    check_cond(Rest, Role, Arg);
                _ ->
                    {false, ?T("当前不可挑战这期Boss")}
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
check_cond([time | Rest], Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{times = Times}}, Arg) ->
    case Times > 0 of
        true ->
            check_cond(Rest, Role, Arg);
        _ ->
            {false, ?T("挑战次数不足")}
    end;
check_cond([formation | Rest], Role, Arg = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_VALENTINE_BOSS) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_cond(Rest, Role, Arg)
    end;
check_cond([defend | Rest], Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{id = Id}}, Arg) ->
    case holiday_valentine_boss_data:get_boss_id(Id) of
        BossId when is_integer(BossId) ->
            #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} = unit_data:get(BossId),
            WorldLev = world_lev:get_world_lev(),
            case unit_monster:gen_fight_objects(WorldLev, BossId) of
                [] ->
                    {false, ?T("怪物配置有问题")};
                [DefendList | _] ->
                    check_cond(Rest, Role, Arg#{defendlist => DefendList, b_formation_type => BFormationType,
                        b_formation_lev => BFormationLev, tarname => TarName});
                _ ->
                    {false, ?T("怪物配置有问题")}
            end;
        _ ->
            {false, ?T("怪物配置有问题")}
    end;
check_cond(_Rest, _Role, _Args) ->
    {false, ?T("战斗参数错误")}.

%%检查购买次数
check_buy_cond([], _Role, #{loss := Loss}) ->
    {ok, Loss};
check_buy_cond([holiday | Rest], Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{camp_id = CampId, id = Id}}, Arg) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3050_func_valentine_boss, ?hd_93050_func_valentine_boss, ?hd_993050_func_valentine_boss]) of
        #holiday{camp_id = CampId} ->
            case get_now_id_time(CampId) of
                {NowId, _Time} when NowId =:= Id ->
                    check_buy_cond(Rest, Role, Arg);
                _ ->
                    {false, ?T("当前不可购买")}
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
check_buy_cond([time | Rest], Role = #role{m_holiday_valentine_boss = #m_holiday_valentine_boss{buy_times = BuyTime, id = Id}}, Arg) ->
    case holiday_valentine_boss_data:get_time(Id) of
        {_FreeTime, CanBuyTime} when BuyTime < CanBuyTime ->
            case BuyTime of
                0 ->
                    check_buy_cond(Rest, Role, Arg#{loss => ?holiday_valentine_boss_buy_loss1});
                1 ->
                    check_buy_cond(Rest, Role, Arg#{loss => ?holiday_valentine_boss_buy_loss2});
                _ ->
                    {false, ?T("已达到购买次数上限")}
            end;
        _ ->
            {false, ?T("已达到购买次数上限")}
    end;
check_buy_cond(_Rest, _Role, _Arg) ->
    {false, ?T("购买参数错误")}.
