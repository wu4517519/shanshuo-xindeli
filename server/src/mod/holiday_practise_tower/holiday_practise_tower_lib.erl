%%----------------------------------------------------
%% 英灵武神殿
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(holiday_practise_tower_lib).
-export([
    zero_flush/1
    ,push/2
    ,push/3
    ,combat/5
    ,combat_over/4
    ,init/0
    ,reset/1
    ,buy_time/1
    ,gm_reset_time/1
    ,gm_set_id/2
    ,log/2
    ,zero_flush_log/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_practise_tower.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("partner.hrl").
-include("avatar.hrl").
-include("activity.hrl").
-include("var.hrl").
-include("gain.hrl").

%%gm重置次数
gm_reset_time(Role = #role{m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{last_buy_times = OldLastBuyTime}}) ->
    FreeTime = ?holiday_practise_tower_free_time,
    BuyTime = ?holiday_practise_tower_buy_time,
    MaxBuyTime = ?holiday_practise_tower_max_buy_time,
    RestTime = ?holiday_practise_tower_reset_time,
    NewMHPractiseTower =
        MHPractiseTower#m_holiday_practise_tower{
            times = FreeTime,
            last_buy_times = min(OldLastBuyTime + BuyTime, MaxBuyTime),
            last_anew_times = RestTime},
    NewRole = Role#role{m_holiday_practise_tower = NewMHPractiseTower},
    NewRole.

%%gm设置层数
gm_set_id(Role = #role{m_holiday_practise_tower = MHPractiseTower}, Id) ->
    NewMHPractiseTower = MHPractiseTower#m_holiday_practise_tower{id = Id, hp_radio = []},
    NewRole = Role#role{m_holiday_practise_tower = NewMHPractiseTower},
    push(NewRole, 29100),
    NewRole.

%% 初始化
init() ->
    #m_holiday_practise_tower{}.

%% @doc 0点日志上报
-spec zero_flush_log(#role{}) -> {ok, #role{}}.
zero_flush_log(Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{id = Id, camp_id = CampId}}) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = CampId} ->
            WorldLev = util:fbin("~w", [world_lev:get_world_lev()]),
            Type = ?LS("英灵武神殿层数"),
            log:save(role_power_info, {Role, Type, Id, WorldLev});
        _ ->
            ok
    end,
    {ok, Role}.

%% @doc 推送相关协议
push(Role = #role{id = RoleId, m_holiday_practise_tower = #m_holiday_practise_tower{camp_id = RoleCampId, id = Id, times = Time, last_buy_times = LastBuyTime, hp_radio = HpRadio, is_recombat = IsReCombat}}, Code = 29100) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = RoleCampId, end_time = EndTime} ->
            LastUnixTime = max(0, EndTime - ?day_s),
            %%boss血条比例
            Radio1 =
                case HpRadio of
                    [{_, Radio} | _] ->
                        Radio;
                    _ ->
                        100
                end,
            {RankList3, RoleRank2} =
                case holiday_practise_tower_mgr:get_practise_tower_rank() of
                    RankList when is_list(RankList) ->
                        RankList1 = util:keys_sort([{asc, #practise_role_rank.rank}], RankList),
                        RankList2 = lists:sublist(RankList1, 3),
                        RoleRank1 =
                            case lists:keyfind(RoleId, #practise_role_rank.id, RankList) of
                                #practise_role_rank{rank = RoleRank} ->
                                    RoleRank;
                                _ ->
                                    0
                            end,
                        {RankList2, RoleRank1};
                    _ ->
                        {[], 0}
                end,
            sys_conn:pack_send(Code, {?true, Id, Time, LastBuyTime, Radio1, LastUnixTime, RankList3, RoleRank2, IsReCombat});
        _ ->
            sys_conn:pack_send(Code, {?false, 0, 0, 0, 0, 0, [], 0, ?false})
    end,
    ok;
push(Role = #role{id = RoleId, m_holiday_practise_tower = #m_holiday_practise_tower{camp_id = RoleCampId, id = Id}}, Code = 29105) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = RoleCampId} ->
            {RoleRank1, Val1, UnixTime1, VideoId1, RankList1} =
                case holiday_practise_tower_mgr:get_practise_tower_rank() of
                    RankList when is_list(RankList) ->
                        case lists:keyfind(RoleId, #practise_role_rank.id, RankList) of
                            #practise_role_rank{rank = RoleRank, val = Val, unixtime = UnixTime, video_id = VideoId} ->
                                {RoleRank, Val, UnixTime, VideoId, RankList};
                            _ ->
                                {0, Id, 0, 0, RankList}
                        end;
                    _ ->
                        {0, 0, 0, 0, []}
                end,
            sys_conn:pack_send(Code, {?true, RankList1, RoleRank1, Val1, UnixTime1, VideoId1});
        _ ->
            sys_conn:pack_send(Code, {?false, [], 0, 0, 0, 0})
    end,
    ok;
push(_, Code) ->
    ?ERR("英灵武神殿协议请求错误，协议号:~w",[Code]),
    ok.

%% @doc 推送相关协议
push(_Role, Code = 29102, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(_Role, Code = 29106, Data) ->
    sys_conn:pack_send(Code, Data),
    ok;
push(#role{}, Code, _Data) ->
    ?ERR("英灵武神殿协议请求错误，协议号:~w",[Code]),
    ok.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{camp_id = RoleCampId,
    id = OldId, times = OldTime, update_unixtime = UpdateUnixTime, last_buy_times = OldLastBuyTime, hp_radio = HpRadio,
    last_anew_times = OldLastAnewTime, is_combat = IsCombat, is_recombat = IsReCombat}}) ->
    FreeTime = ?holiday_practise_tower_free_time,
    BuyTime = ?holiday_practise_tower_buy_time,
    MaxBuyTime = ?holiday_practise_tower_max_buy_time,
    RestTime = ?holiday_practise_tower_reset_time,
    Now = date:unixtime(),
    NewRole =
        case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
            %%还有活动
            #holiday{camp_id = RoleCampId} ->
                NewMHPractiseTower =
                    case date:day_diff(Now, UpdateUnixTime) of
                        %%距离上次刷新超过一天 重置次数
                        DiffDay when DiffDay > 0 ->
                            MHPractiseTower1  =
                                MHPractiseTower#m_holiday_practise_tower{
                                    times = FreeTime,
                                    last_buy_times = min(OldLastBuyTime + BuyTime * DiffDay, MaxBuyTime),
                                    last_anew_times = RestTime,
                                    update_unixtime = Now},
                            MHPractiseTower1;
                        _ ->
                            MHPractiseTower
                    end,
                Role#role{m_holiday_practise_tower = NewMHPractiseTower};
            %%有新活动
            #holiday{camp_id = NewCampId} ->
                NewMHPractiseTower  =
                    MHPractiseTower#m_holiday_practise_tower{
                        camp_id = NewCampId,
                        id = 0,
                        times = FreeTime,
                        last_buy_times = BuyTime,
                        last_anew_times = RestTime,
                        update_unixtime = Now,
                        hp_radio = [],
                        is_combat = {?false, []},
                        is_recombat = ?false},
                Role#role{m_holiday_practise_tower = NewMHPractiseTower};
            %%活动结束
            _ when RoleCampId > 0 ->
                NewMHPractiseTower  =
                    MHPractiseTower#m_holiday_practise_tower{
                        camp_id = 0,
                        id = 0,
                        times = 0,
                        last_buy_times = 0,
                        last_anew_times = 0,
                        update_unixtime = 0,
                        hp_radio = [],
                        is_combat = {?false, []},
                        is_recombat = ?false,
                        save_list = [RoleCampId, OldId, OldTime, OldLastBuyTime, OldLastAnewTime, UpdateUnixTime, HpRadio, IsCombat, IsReCombat]},
                Role#role{m_holiday_practise_tower = NewMHPractiseTower};
            %%没有活动
            _ ->
                Role
        end,
    push(NewRole, 29100),
    {ok, NewRole}.

%% @doc 发起挑战
-spec combat(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, string()}.
combat(Role = #role{ui_combat_type = UICombatType, m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{times = OldTime, camp_id = CampId, is_recombat = IsReCombat}}, Id, FormationType, PosInfo, HallowId) ->
    case check_cond([id, holiday, time, formation, defend, atk_group], Role, #{id => Id, formation => FormationType, pos_info => PosInfo, hallows_id => HallowId}) of
        {ok, DefendList, BFormationType, BFormationLev, TarName, AtkGroup0} ->
            CombatType = ?COMBAT_TYPE_PRACTISE_TOWER,
            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_PRACTISE_TOWER) ++ hallows_lib:gen_fight_object(Role, HallowId) ++ AtkGroup0,
            {ok, CRole0} = role_convert:do(combat_role, Role),
            CRole = case UICombatType == ?COMBAT_TYPE_PRACTISE_TOWER of
                        true -> CRole0;
                        _ -> CRole0#combat_role{auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false, is_auto = true, is_offline = true, conn_pid = 0}
                    end,
            Args = #{
                on_role_combat_end => {?MODULE, combat_over, [{Id, CampId, IsReCombat}]}
                ,ext_args => [{is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                ,target_role_name => TarName,  combat_role => CRole
            },
            case combat_lib:start_combat(Role, CombatType, AtkGroup, [DefendList], Args) of
                {ok, _CombatPid} ->
                    NewTime =
                        case IsReCombat =:= ?true of
                            true ->
                                OldTime;
                            _ ->
                                max(0, OldTime - 1)
                        end,
                    NewMHPractiseTower = MHPractiseTower#m_holiday_practise_tower{times = NewTime, is_combat = {?false, []}, is_recombat = ?false},
                    Role1 = Role#role{m_holiday_practise_tower = NewMHPractiseTower},
                    push(Role1, 29100),
                    holiday:push_bid_can_reward(Role1, ?hd_93053_func_practise_tower),
                    Role2 = log_combat(Role1, [first_combat, combat], #{is_combat => IsReCombat, id => Id}),
                    case formation:set_sys_formation(Role2, ?FORMATION_SYS_TYPE_PRACTISE_TOWER, FormationType, PosInfo, HallowId) of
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
combat_over(Role = #role{id = RoleId, lev = RoleLev, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}, power = Power, name = Name,
    partner_bag = #partner_bag{partner_list = PartnerList}, m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{camp_id = CampId, last_anew_times = LastAnewTime}},
    #combat_result{replay_id = ReplayId, total_hurt = Dps, result = ?COMBAT_RESULT_WIN, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics, a_stat_info = ARemainHp},
    #combat{target_role_name = TargetName}, {Id, OldCampId, IsReCombat}) ->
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
    log_combat_over(Role, [win], #{is_combat => IsReCombat, id => Id, a_stat_info => ARemainHp}),
    %%执行奖励
    case holiday_practise_tower_data:get_reward(Id) of
        Reward when is_list(Reward) ->
            %%推送战斗伤害情况
            push(Role, 29102, {?true, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, Reward, LastAnewTime, Id}),
            Gain = format:val_to_gain(Reward, holiday_practise_tower),
            case role_gain:do(Role, Gain) of
                {ok, GainRole} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("武神殿"), util:fbin(?LS("武神殿_通关奖励 关数:~w"), [Id])),
                    case OldCampId =:= CampId of
                        true ->
                            {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                            PractiseRank = #practise_role_rank{id = RoleId, lev = RoleLev, face_id = FaceId, avatar_bid = AvatarBid,
                                name = Name, val = Id, unixtime = date:unixtime(), power = Power, face_update_time = FaceUpdateTime,
                                face_file = FaceFile, video_id = ReplayId},
                            holiday_practise_tower_mgr:info({in_rank, PractiseRank}),
                            NewMHPractiseTower = MHPractiseTower#m_holiday_practise_tower{id = Id, hp_radio = []},
                            NewRole = GainRole#role{m_holiday_practise_tower = NewMHPractiseTower},
                            push(NewRole, 29100),
                            {ok, NewRole};
                        _ ->
                            {ok, GainRole}
                    end;
                _ ->
                    ?ERR("英灵武神殿奖励失败玩家:~ts id:~w, 关卡数id:~w", [Role#role.name, Role#role.id, Id]),
                    {ok, Role}
            end;
        _ ->
            ?ERR("英灵武神殿奖励失败玩家:~ts id:~w, 关卡数id:~w", [Role#role.name, Role#role.id, Id]),
            {ok, Role}
    end;
combat_over(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, m_holiday_practise_tower = MHPractiseTower =
    #m_holiday_practise_tower{camp_id = CampId, hp_radio = HpRadio, last_anew_times = LastAnewTime}},
    #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics, b_stat_info = BRemainHp},
    #combat{target_role_name = TargetName}, {Id, OldCampId, IsReCombat}) ->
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
    push(Role, 29102, {?false, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, [], LastAnewTime, Id}),
    log_combat_over(Role, [lose], #{is_combat => IsReCombat, id => Id}),
    NewRole =
        case CampId =:= OldCampId of
            true ->
                NewHpRadio = merge_hp(HpRadio, BRemainHp),
                NewMHPractiseTower = MHPractiseTower#m_holiday_practise_tower{hp_radio = NewHpRadio, is_combat = {?true, HpRadio}},
                Role1 = Role#role{m_holiday_practise_tower = NewMHPractiseTower},
                Role1;
            _ ->
                Role
        end,
    push(NewRole, 29100),
    {ok, NewRole}.

%% @doc 选择重新挑战
-spec reset(#role{}) -> {ok, #role{}} | {false, string()}.
reset(Role = #role{m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{last_anew_times = OldAnewTime}}) ->
    case check_reset_cond([holiday, time, flag], Role, #{}) of
        {ok, HpRadio} ->
            NewMHPractiseTower = MHPractiseTower#m_holiday_practise_tower{is_combat = {?false, []}, hp_radio = HpRadio,
                last_anew_times = max(0, OldAnewTime - 1), is_recombat = ?true},
            NewRole = Role#role{m_holiday_practise_tower = NewMHPractiseTower},
            push(NewRole, 29100),
            {ok, NewRole};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 购买挑战次数
-spec buy_time(#role{}) -> {ok, #role{}} | {false, string()}.
buy_time(Role) ->
    case check_buy_cond([holiday, time], Role, #{}) of
        {ok, Loss} ->
            NewLossList = format:val_to_loss(Loss, holiday_practise_tower),
            case role_gain:do(Role, NewLossList) of
                {ok, LossRole = #role{m_holiday_practise_tower = MHPractiseTower = #m_holiday_practise_tower{last_buy_times = OldLastBuyTime, times = OldTime}}} ->
                    NewMHValentineBoss = MHPractiseTower#m_holiday_practise_tower{last_buy_times = max(0, OldLastBuyTime - 1), times = OldTime + 1},
                    NewRole = LossRole#role{m_holiday_practise_tower = NewMHValentineBoss},
                    log:log_gain(NewLossList, Role, NewRole, ?LS("武神殿"), ?LS("武神殿_购买挑战次数")),
                    push(NewRole, 29100),
                    holiday:push_bid_can_reward(NewRole, ?hd_93053_func_practise_tower),
                    {ok, NewRole};
                _ ->
                    {false, ?T("")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

%%日志上报
log(Role, 1) ->
    LogList = var:get_var(Role, day, ?var_day_log_holiday_practise_tower_log, []),
    case lists:member(?holiday_practise_tower_log_enter_1, LogList) of
        true ->
            Role;
        _ ->
            log:save(join, {Role, ?LS("英灵武神殿"), ?LS("进入活动界面")}),
            NewRole = var:set_var(Role, day, ?var_day_log_holiday_practise_tower_log, [?holiday_practise_tower_log_enter_1 | LogList]),
            NewRole
    end;
log(Role, 2) ->
    LogList = var:get_var(Role, day, ?var_day_log_holiday_practise_tower_log, []),
    case lists:member(?holiday_practise_tower_log_enter_2, LogList) of
        true ->
            Role;
        _ ->
            log:save(join, {Role, ?LS("英灵武神殿"), ?LS("进入爬塔界面")}),
            NewRole = var:set_var(Role, day, ?var_day_log_holiday_practise_tower_log, [?holiday_practise_tower_log_enter_2 | LogList]),
            NewRole
    end;
log(Role, _Type) ->
    Role.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%战斗前检查
check_cond([], _Role, _Arg = #{defendlist := DefendList, b_formation_type := BFormationType, b_formation_lev := BFormationLev, tarname := TarName, atk_group := AtkGroup}) ->
    {ok, DefendList, BFormationType, BFormationLev, TarName, AtkGroup};
check_cond([id | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{id = RoleId}}, Arg = #{id := Id}) ->
    case RoleId +1 =:= Id of
        true ->
            check_cond(Rest, Role, Arg);
        _ ->
            {false, ?T("当前不能挑战此boss")}
    end;
check_cond([holiday | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{camp_id = CampId}}, Arg) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = CampId, end_time = EndTime} ->
            Now = date:unixtime(),
            case EndTime - Now > ?day_s of
                true ->
                    check_cond(Rest, Role, Arg);
                _ ->
                    {false, ?T("当前不在挑战时间")}
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
check_cond([time | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{times = Times, is_recombat = IsCombat}}, Arg) ->
    case IsCombat of
        ?true ->
            check_cond(Rest, Role, Arg);
        _ ->
            case Times > 0 of
                true ->
                    check_cond(Rest, Role, Arg);
                _ ->
                    {false, ?T("挑战次数不足")}
            end
    end;
check_cond([formation | Rest], Role, Arg = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_PRACTISE_TOWER) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_cond(Rest, Role, Arg)
    end;
check_cond([defend | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{hp_radio = HpRadio}}, Arg = #{id := Id}) ->
    case holiday_practise_tower_data:get_boss_id(Id) of
        BossId when is_integer(BossId) ->
            #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} = unit_data:get(BossId),
            WorldLev = world_lev:get_world_lev(),
            case unit_monster:gen_fight_objects(WorldLev, BossId) of
                [] ->
                    {false, ?T("怪物配置有问题")};
                [DefendList | _] ->
                    Fun = fun(F = #fight_object{pos = Pos, hp_max = HpMax}, Acc) ->
                        NewPos = Pos + 9,
                        case lists:keyfind(NewPos, 1, HpRadio) of
                            {NewPos, Radio} ->
                                NewF = F#fight_object{hp = round(Radio * HpMax / 100)},
                                [NewF | Acc];
                            _ ->
                                [F | Acc]
                        end
                          end,
                    NewDefendList = lists:foldl(Fun, [], DefendList),
                    check_cond(Rest, Role, Arg#{defendlist => NewDefendList, b_formation_type => BFormationType,
                        b_formation_lev => BFormationLev, tarname => TarName});
                _ ->
                    {false, ?T("怪物配置有问题")}
            end;
        _ ->
            {false, ?T("已达到最大通关数")}
    end;
check_cond([atk_group | Rest], Role, Arg = #{formation := FormationType, pos_info := PosInfo, id := Id}) ->
    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
    AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
    AllPower = lists:sum([Power || #fight_object{power = Power} <- AtkGroup0]),
    NewAtkGroup =
        case holiday_practise_tower_data:get_buff_ext(Id) of
            {Power, AttrExt, AttrBids} when AllPower >= Power ->
                AtkGroup1 = add_attr(AtkGroup0, AttrExt, AttrBids, []),
                AtkGroup1;
            _ ->
                AtkGroup0
        end,
    check_cond(Rest, Role, Arg#{atk_group => NewAtkGroup});
check_cond(_Rest, _Role, _Args) ->
    {false, ?T("战斗参数错误")}.

%%给符合条件的加buff
add_attr([], _AttrExt, _AttrBids, AtkGroup) ->
    AtkGroup;
add_attr([F = #fight_object{object_bid = Bid} | Rest], AttrExt, AttrBids, AtkGroup) ->
    case lists:member(Bid, AttrBids) of
        true ->
            F1 = combat_lib:add_base_attr(F, AttrExt),
            add_attr(Rest, AttrExt, AttrBids, [F1 | AtkGroup]);
        _ ->
            add_attr(Rest, AttrExt, AttrBids, [F | AtkGroup])
    end.

%%继承boss血量
merge_hp(HpRadio, []) ->
    HpRadio;
merge_hp(HpRadio, [#{pos := Pos, is_boss := true, hp := Hp, hp_max := HpMax} | T]) ->
    merge_hp(lists:keystore(Pos, 1, HpRadio, {Pos, util:ceil(Hp * 100 / HpMax)}), T);
merge_hp(HpRadio, [_ | T]) ->
    merge_hp(HpRadio, T);
merge_hp(HpRadio, _) ->
    HpRadio.

%%检测重新挑战条件
check_reset_cond([], _Role, #{hp_radio := HpRadio}) ->
    {ok, HpRadio};
check_reset_cond([holiday | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{camp_id = CampId}}, Arg) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = CampId} ->
            check_reset_cond(Rest, Role, Arg);
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
check_reset_cond([time | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{last_anew_times = Time}}, Arg) ->
    case Time > 0  of
        true ->
            check_reset_cond(Rest, Role, Arg);
        _ ->
            {false, ?T("没有重置挑战的次数了")}
    end;
check_reset_cond([flag | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{is_combat = IsCombat}}, Arg) ->
    case IsCombat of
        {?true, HpRadio} ->
            check_reset_cond(Rest, Role, Arg#{hp_radio => HpRadio});
        _ ->
            {false, ?T("当前不可以重置")}
    end;
check_reset_cond(_Rest, _Role, _Args) ->
    {false, ?T("参数错误")}.

%%检查购买次数
check_buy_cond([], _Role, #{loss := Loss}) ->
    {ok, Loss};
check_buy_cond([holiday | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{camp_id = CampId}}, Arg) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
        #holiday{camp_id = CampId, end_time = EndTime} ->
            Now = date:unixtime(),
            case EndTime - Now > ?day_s of
                true ->
                    check_buy_cond(Rest, Role, Arg);
                _ ->
                    {false, ?T("当前不在挑战期间")}
            end;
        _ ->
            {false, ?T("当前不在活动期间")}
    end;
check_buy_cond([time | Rest], Role = #role{m_holiday_practise_tower = #m_holiday_practise_tower{times = Time, last_buy_times = BuyTime}}, Arg) ->
    FreeTime = ?holiday_practise_tower_free_time,
    case Time >= FreeTime of
        true ->
            {false, ?T("当前无需购买")};
        _ ->
            case BuyTime > 0 of
                true ->
                    check_buy_cond(Rest, Role, Arg#{loss => ?holiday_practise_tower_buy_loss});
                _ ->
                    {false, ?T("已达到购买次数上限")}
            end
    end;
check_buy_cond(_Rest, _Role, _Arg) ->
    {false, ?T("购买参数错误")}.

%%战斗前日志上报
log_combat(Role, [], _Arg) ->
    Role;
log_combat(Role, [first_combat | Rest], Arg) ->
    LogList = var:get_var(Role, day, ?var_day_log_holiday_practise_tower_log, []),
    case lists:member(?holiday_practise_tower_log_enter_3, LogList) of
        true ->
            log_combat(Role, Rest, Arg);
        _ ->
            log:save(join, {Role, ?LS("英灵武神殿"), ?LS("每日参与爬塔")}),
            NewRole = var:set_var(Role, day, ?var_day_log_holiday_practise_tower_log, [?holiday_practise_tower_log_enter_3 | LogList]),
            log_combat(NewRole, Rest, Arg)
    end;
log_combat(Role = #role{power = Power}, [combat | Rest], Arg = #{is_combat := IsReCombat, id := Id}) ->
    case IsReCombat of
        ?true ->
            log:save(join, {Role, ?LS("英灵武神殿"), util:fbin(?LS("英灵武神殿~w层重新挑战"), [Id]), 1, Power});
        _ ->
            log:save(task, {Role, 0, Id, util:fbin(?LS("英灵武神殿层数~w"), [Id]), 112, ?LS("英灵武神殿胜率"), ?LS("任务开始")}),
            log:save(join, {Role, ?LS("英灵武神殿"), util:fbin(?LS("英灵武神殿~w层挑战"), [Id]), 1, Power})
    end,
    log_combat(Role, Rest, Arg);
log_combat(Role, _, _Arg) ->
    Role.

%%战斗结束日志上报
log_combat_over(_Role, [], _Arg) ->
    ok;
log_combat_over(Role = #role{power = Power}, [win | Rest], Arg = #{is_combat := IsReCombat, id := Id, a_stat_info := ARemainHp}) ->
    Fun = fun(#{object_name := Name}, AccMsg) ->
        Msg = util:fbin("~ts ",[Name]),
        <<AccMsg/binary, Msg/binary>>
           end,
    LogInfo = lists:foldl(Fun, <<>>, ARemainHp),
    case IsReCombat of
        ?true ->
            log:save(task, {Role, 1, Id, util:fbin(?LS("英灵武神殿层数~w"), [Id]), 112, ?LS("英灵武神殿胜率"), ?LS("战斗胜利")}),
            log:save(join, {Role, ?LS("英灵武神殿"), util:fbin(?LS("英灵武神殿~w层通关"), [Id]), 1, Power, LogInfo}),
            log:save(join, {Role, ?LS("英灵武神殿"), util:fbin(?LS("英灵武神殿~w层重新通关"), [Id]), 1, Power, LogInfo});
        _ ->
            log:save(task, {Role, 1, Id, util:fbin(?LS("英灵武神殿层数~w"), [Id]), 112, ?LS("英灵武神殿胜率"), ?LS("战斗胜利")}),
            log:save(join, {Role, ?LS("英灵武神殿"), util:fbin(?LS("英灵武神殿~w层通关"), [Id]), 1, Power, LogInfo})
    end,
    log_combat_over(Role, Rest, Arg);
log_combat_over(Role, [lose | Rest], Arg = #{is_combat := IsReCombat, id := Id}) ->
    case IsReCombat of
        ?true ->
            ok;
        _ ->
            log:save(task, {Role, 2, Id, util:fbin(?LS("英灵武神殿层数~w"), [Id]), 112, ?LS("英灵武神殿胜率"), ?LS("战斗失败")})
    end,
    log_combat_over(Role, Rest, Arg);
log_combat_over(_Role, _, _Arg) ->
    ok.


