%%----------------------------------------------------
%% 年兽事件处理
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_evt_lib).
-export([
    combat/6
    ,combat_over/4
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_nian.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("unit.hrl").
-include("avatar.hrl").
-include("drop.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% @doc 战斗接口
-spec combat(#role{}, #m_holiday_nian{}, #nian_tile{}, list(), #holiday_nian_evt_data{}, tuple()) -> {ok, #role{}, #m_holiday_nian{}, #nian_tile{}} | {false, string()}.
combat(Role, HolidayNian = #m_holiday_nian{timer_monster_combat_time = {TimerCanTime, TimerBuyTime}, gold_monster_combat_time = {GoldCanTime, GoldBuyTime}}, NianTile = #nian_tile{index = Index}, Ext, EvtData = #holiday_nian_evt_data{ext = DataExt, type = Type}, Args) ->
    case check_combat([formation, defend, is_auto], Role, HolidayNian, NianTile, Ext, #{ext => DataExt, type => Type}) of
        {ok, DefendList, BFormationType, TarName, AFormationType, AHallowsId, PosInfo, IsAuto} ->
            FormationLev = formation_lib:get_formation_lev(Role, AFormationType),
            CombatType = ?COMBAT_TYPE_HOLIDAY_NIAN,
            FormationLev = formation_lib:get_formation_lev(Role, AFormationType),
            FightPos = formation_lib:gen_fight_pos(PosInfo, AFormationType),
            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
            AtkGroup = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, AHallowsId) ++ AtkGroup0,
            CombatArgs = #{on_role_combat_end => {?MODULE, combat_over, [{Index, Ext, EvtData, Args}]}
                ,formation => [{?COMBAT_GROUP_A, AFormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}]
                ,target_role_name => TarName
                ,ext_args => [{cli_ext_args, [Type]}, {is_show_panel, false}]},
            NewCombatArgs =
                case IsAuto of
                    ?true ->
                        {ok, CRole0} = role_convert:do(combat_role, Role),
                        CRole = CRole0#combat_role{conn_pid = 0, watching = ?false, is_auto = true},
                        CombatArgs#{combat_role => CRole, is_robot => IsAuto};
                    _ ->
                        CombatArgs
                end,
            case combat_lib:start_combat(Role, CombatType, AtkGroup, [DefendList], NewCombatArgs) of
                {ok, _CombatPid} ->
                    NewHolidayNian =
                        case Type of
                            ?holiday_nian_event_timer_monster ->
                                HolidayNian#m_holiday_nian{timer_monster_combat_time = {max(0, TimerCanTime - 1), TimerBuyTime}};
                            ?holiday_nian_event_gold_monster ->
                                HolidayNian#m_holiday_nian{gold_monster_combat_time = {max(0, GoldCanTime - 1), GoldBuyTime}};
                            _ ->
                                HolidayNian
                        end,
                    Role1 =
                    case Type of
                        ?holiday_nian_event_monster ->
                            role_trigger:fire(#evt_nian_fight_monster{}, Role);
                        ?holiday_nian_event_gold_monster ->
                            role_trigger:fire([#evt_nian_fight_gold_monster{}, #evt_nian_fight_big_monster{}], Role);
                        _ ->
                            role_trigger:fire(#evt_nian_fight_big_monster{}, Role)
                    end,

                    case formation:set_sys_formation(Role1, ?FORMATION_SYS_TYPE_HOLIDAY_NIAN, AFormationType, PosInfo, AHallowsId) of
                        {ok, NewRole} ->
                            {ok, NewRole, NewHolidayNian, NianTile};
                        _ ->
                            {ok, Role1, NewHolidayNian, NianTile}
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("无法发起战斗")}
            end;
        {false, Reason} ->
            {false, Reason}
    end.

gold_has_combat_num(Role = #role{m_holiday_nian = #m_holiday_nian{gold_monster_combat_time = {LastTime, BuyTime}}}) -> 
    case var:get_var(Role, other, gold_monster_rank_add_num, 0) of
        0 -> %% 修复后还没有全服补一次
            ?holiday_nian_gold_monster_free_time + BuyTime - LastTime;
        _ -> %% 修复后全服补一次次数
            ?holiday_nian_gold_monster_free_time + BuyTime + 1 - LastTime 
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
%%特殊处理限时年兽事件
combat_over(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, id = RId, name = Name, lev = RoleLev, power = Power, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}},
    #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Index, _Ext, _EvtData = #holiday_nian_evt_data{type = Type, id = EvtId}, _Args})
    when Type =:= ?holiday_nian_event_timer_monster orelse Type =:= ?holiday_nian_event_gold_monster ->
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

    %%上排行榜
    Role1 = 
    case Type of
        ?holiday_nian_event_timer_monster ->
            log:save(task, {Role, 0, EvtId, ?LS("限时年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            log:save(task, {Role, 1, EvtId, ?LS("限时年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            holiday_nian_mgr:info({timer_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps}),
            Role;
        _ ->
            log:save(task, {Role, 0, EvtId, ?LS("金色年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            log:save(task, {Role, 1, EvtId, ?LS("金色年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
            case var:get_var(Role, other, gold_monster_rank_dps_repair, 0) of
                0 -> %% 修复后首次挑战
                    HasCombatNum = gold_has_combat_num(Role),
                    holiday_nian_mgr:info({gold_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps, Dps * HasCombatNum}),
                    ?INFO("~ts==  gold_monster_rank_dps_repair == ~w", [Role#role.name, {Dps, HasCombatNum, Dps * HasCombatNum}]),
                    var:set_var(Role, other, gold_monster_rank_dps_repair, 1);
                _ ->
                    holiday_nian_mgr:info({gold_monster_rank, RId, RoleLev, FaceId, AvatarBid, Name, Power, Dps}),
                    Role
            end
    end,

    %%执行奖励
   case holiday_nian_data:get_monster_reward({Dps, Type}) of
       DropIdList when is_list(DropIdList) ->
           RewardList =
               case drop_lib:common_drop2(Role, DropIdList) of
                   [{_, DropItems, _, _}] ->
                       [{Bid, Val} || {Bid, _, Val} <- DropItems];
                   _ ->
                       []
               end,
           %%推送战斗伤害情况
           holiday_nian:push(Role, 28209, {Type, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, Index, RewardList, ?COMBAT_RESULT_WIN}),
           Gain = format:val_to_gain(RewardList, holiday_nian),
           case role_gain:do(Role1, Gain) of
               {ok, GainRole} ->
                   log:log_gain(Gain, Role, GainRole, ?LS("年兽活动"), ?LS("年兽活动")),
                   LogRole = log_combat_over(Dps, Type, GainRole),
                   {ok, LogRole};
               _ ->
                   {ok, Role}
           end;
       _ ->
           {ok, Role}
   end;
%%小年兽战斗胜利
combat_over(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, m_holiday_nian = HolidayNian = #m_holiday_nian{tile_list = TileList}},
    #combat_result{result = ?COMBAT_RESULT_WIN, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Index, Ext, EvtData = #holiday_nian_evt_data{type = Type, win_reward_list = WindRewardIdList}, Args}) ->
    case lists:keyfind(Index, #nian_tile.index, TileList) of
        NianTile = #nian_tile{} ->
            case holiday_nian_evt:action(Role, HolidayNian, NianTile, Ext, EvtData, [delete, reward], Args#{flag => ?true}) of
                {ok, NewRole} ->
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
                    PushRewardList = get_combat_reward_list(Role, WindRewardIdList, []),
                    %%推送战斗伤害情况
                    holiday_nian:push(NewRole, 28209, {Type, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, Index, PushRewardList, ?COMBAT_RESULT_WIN}),
                    {ok, NewRole};
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
%%战斗失败
combat_over(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}}, #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Index, _Ext, _EvtData = #holiday_nian_evt_data{type = Type, id = EvtId}, _Args}) ->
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
    %%推送战斗伤害情况
    holiday_nian:push(Role, 28209, {Type, Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, Index, [], ?COMBAT_RESULT_LOSE}),
    log:save(task, {Role, 0, EvtId, ?LS("小年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
    log:save(task, {Role, 2, EvtId, ?LS("小年兽"), 106, ?LS("年兽任务事件"), ?LS("年兽任务事件")}),
    {ok, Role};
combat_over(Role, _, _, _) ->
    {ok, Role}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检查战斗条件
check_combat([], _Role, _HolidayNian, _NianTile, _Ext,
    #{defend_list := DefendList, bformation_type := BFormationType, tarname := TarName, hallows_id := NewHallowsId, formation_type := AFormationType, pos_info := PosInfo, is_auto := IsAuto}) ->
    {ok, DefendList, BFormationType, TarName, AFormationType, NewHallowsId, PosInfo, IsAuto};
check_combat([formation | Rest], Role, HolidayNian, NianTile, Ext, Args) ->
    {NewFormationType, NewHallowsId, PosInfo} =
        case lists:keyfind(?holiday_nian_proto28203_4, 1, Ext) of
            {_, ?true, _} ->
                #formation_sys{type = AutoFormationType, pos_info = AutoPosInfo, hallows_id = AutoHallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_NIAN),
                NewAutoPosInfo = [{AutoPos, AutoId} || #formation_pos{pos = AutoPos, id = AutoId} <- AutoPosInfo],
                {AutoFormationType, AutoHallowsId, NewAutoPosInfo};
            _ ->
                %%战斗阵法
                RoleFormationType =
                    case lists:keyfind(?holiday_nian_proto28203_1, 1, Ext) of
                        {_, FormationType, _} ->
                            FormationType;
                        _ ->
                            1
                    end,
                %%神器信息
                RoleHallowsId =
                    case lists:keyfind(?holiday_nian_proto28203_2, 1, Ext) of
                        {_, HallowsId, _} ->
                            HallowsId;
                        _ ->
                            0
                    end,
                RolePosInfo = [{Pos, Id} || {?holiday_nian_proto28203_3, Pos, Id} <- Ext],
                {RoleFormationType, RoleHallowsId, RolePosInfo}
        end,
    case formation:check_formation_pos_info(Role, NewFormationType, PosInfo, NewHallowsId, ?FORMATION_SYS_TYPE_HOLIDAY_NIAN) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_combat(Rest, Role, HolidayNian, NianTile, Ext, Args#{formation_type => NewFormationType, hallows_id => NewHallowsId, pos_info => PosInfo})
    end;
check_combat([defend | Rest], Role, HolidayNian, NianTile = #nian_tile{ext = [DefendInformation]}, Ext, Args = #{ext := DataExt, type := Type}) ->
    case get_fight_robot(Role, DefendInformation, DataExt, Type) of
        {FormationType, Name, FOL0} ->
            check_combat(Rest, Role, HolidayNian, NianTile, Ext, Args#{defend_list => FOL0, bformation_type => FormationType, tarname => Name});
        {false, Reason} ->
            {false, Reason}
    end;
check_combat([is_auto | Rest], Role, HolidayNian = #m_holiday_nian{timer_monster_combat_time = {TimerLastTime, TimerBuyTime}, gold_monster_combat_time = {GoldLastTime, GoldBuyTime}}, NianTile, Ext, Args = #{type := Type}) ->
        case lists:keyfind(?holiday_nian_proto28203_4, 1, Ext) of
            {_, ?true, _} ->
                case Type of
                    ?holiday_nian_event_timer_monster ->
                        TimerFreeTime = ?holiday_nian_timer_monster_free_time,
                        case TimerLastTime >= TimerFreeTime + TimerBuyTime of
                            true ->
                                {false, ?T("需要挑战过一次才能跳过战斗")};
                            _ ->
                                check_combat(Rest, Role, HolidayNian, NianTile, Ext, Args#{is_auto => ?true})
                        end;
                    ?holiday_nian_event_gold_monster ->
                        GoldFreeTime = ?holiday_nian_gold_monster_free_time,
                        case GoldLastTime >= GoldFreeTime + GoldBuyTime of
                            true ->
                                {false, ?T("需要挑战过一次才能跳过战斗")};
                            _ ->
                                check_combat(Rest, Role, HolidayNian, NianTile, Ext, Args#{is_auto => ?true})
                        end;
                    _ ->
                        {false, ?T("不能跳过战斗")}
                end;
            _ ->
                check_combat(Rest, Role, HolidayNian, NianTile, Ext, Args#{is_auto => ?false})
        end;
check_combat(_Reason, _Role, _HolidayNian, _NianTile, _Ext, _Args) ->
    {false, ?T("战斗参数错误")}.

%%得到战斗怪物数据
get_fight_robot(_Role,  {FightId, Name, FormationType, _PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}, DataExt, _Type) when is_integer(FightId) ->
    NewStrengthRadio =
        case lists:keyfind(strength, 1, DataExt) of
            {strength, StrengthRadio} ->
                StrengthRadio;
            _ ->
                1000
        end,
    #formation_data{pos = FightPosList} = formation_data:get_formation(FormationType),
    Fun = fun(P = #partner{id = PId, all_attr = AllAttr}) ->
        FightPos = list_util:keyfind(PId, FightPosList),
        NAttr = base_ratio(NewStrengthRadio, AllAttr),
        NewP = P#partner{all_attr = NAttr},
        FO = partner_lib:gen_fight_object({1, <<>>}, 0, NewP, combat_lib:is_leader(FightPos), {1, <<>>}, ?true),
        FO#fight_object{pos = FightPos}
          end,
    FOL0 = sprite_tree:gen_robot_fight_object(SpriteLev, SpriteBreakLev, Sprites) ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsStep, HallowsSkill) ++ [Fun(P) || P <- Partners],
    {FormationType, Name, FOL0};
get_fight_robot(_Role, BossId, _DataExt, Type) when is_integer(BossId) ->
    #unit_data{formation = {FormationType, _BFormationLev}, name = TarName} = unit_data:get(BossId),
    WorldLev = world_lev:get_world_lev(),
    case holiday_nian_data:get_monster_lev({WorldLev, Type}) of
        MonsterLev when is_integer(MonsterLev) ->
            case unit_monster:gen_fight_objects(MonsterLev, BossId) of
                [] ->
                    {false, ?T("怪物配置有问题")};
                [DefendList | _] ->
                    {FormationType, TarName, DefendList};
                _ ->
                    {false, ?T("怪物配置有问题")}
                end;
        _ ->
            {false, ?T("没有对应的年兽等级")}
    end;
get_fight_robot(_Role, {BossId, Lev, _AllPower}, _DataExt, _Type) ->
    #unit_data{formation = {FormationType, _BFormationLev}, name = TarName} = unit_data:get(BossId),
    case unit_monster:gen_fight_objects(Lev, BossId) of
        [] ->
            {false, ?T("怪物配置有问题")};
        [DefendList | _] ->
            {FormationType, TarName, DefendList};
        _ ->
            {false, ?T("怪物配置有问题")}
    end;
get_fight_robot(_Role, _DefendInformation, _DataExt, _Type) ->
    {false, ?T("没有战斗怪物")}.

%%属性加成
base_ratio(Ratio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * Ratio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * Ratio / 1000)
    }.

%%获得推送奖励
get_combat_reward_list(_Role, [], ItemsList) ->
    ItemsList;
get_combat_reward_list(Role, [Id | Rest], ItemsList) ->
    case holiday_nian_data:get_reward(Id) of
        {?holiday_nian_reward_item, RewardList} when is_list(RewardList) ->
            get_combat_reward_list(Role, Rest, RewardList ++ ItemsList);
        {?holiday_nian_reward_drop, DropList} when is_list(DropList) ->
            RewardList =
                case drop_lib:common_drop(Role, DropList) of
                    [{_, DropItems, _, _}] ->
                        [{Bid, Val} || {Bid, _, Val} <- DropItems];
                    _ ->
                        []
                end,
            get_combat_reward_list(Role, Rest, RewardList ++ ItemsList);
        _ ->
            get_combat_reward_list(Role, Rest, ItemsList)
    end;
get_combat_reward_list(_Role, _, ItemsList) ->
    ItemsList.

%%大年兽日志上报
log_combat_over(Dps, Type, Role) ->
    NewRole =
    case holiday_nian_data:get_log_dps({Dps, Type}) of
        DpsHigh when is_integer(DpsHigh)  ->
            case Type of
                ?holiday_nian_event_timer_monster ->
                    log:save(join, {Role, ?LS("新年年兽事件参与"), util:fbin(?LS("限时年兽挑战获得奖励-~w"), [DpsHigh])}),
                    case var:get_var(Role, day, ?var_day_holiday_nian_log_monster, {?false, ?false}) of
                        {?false, GoldFlag} ->
                            log:save(join, {Role, ?LS("新年年兽事件参与"), util:fbin(?LS("首次限时年兽挑战获得奖励-~w"), [DpsHigh])}),
                            var:set_var(Role, day, ?var_day_holiday_nian_log_monster, {?true, GoldFlag});
                        _ ->
                            Role
                    end;
                _ ->
                    log:save(join, {Role, ?LS("新年年兽事件参与"), util:fbin(?LS("金色年兽挑战获得奖励-~w"), [DpsHigh])}),
                    case var:get_var(Role, day, ?var_day_holiday_nian_log_monster, {?false, ?false}) of
                        {TimerFlag, ?false} ->
                            log:save(join, {Role, ?LS("新年年兽事件参与"), util:fbin(?LS("首次金色年兽挑战获得奖励-~w"), [DpsHigh])}),
                            var:set_var(Role, day, ?var_day_holiday_nian_log_monster, {TimerFlag, ?true});
                        _ ->
                            Role
                    end
            end;
        _ ->
            Role
    end,
    NewRole.
