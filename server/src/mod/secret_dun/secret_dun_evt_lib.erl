%%----------------------------------------------------
%% 事件具体处理
%%
%% @author linguohui
%%----------------------------------------------------
-module(secret_dun_evt_lib).
-export([
    collective_reply/3
%%    ,answer/2
%%    ,guess/1
    ,conversation/2
    ,combat/7
    ,do_match_by_power/4
    ,combat_over/4
    ,change_platform/2
    ,change_status/1
    ,hide/3
    ,get_name/1
    ,get_no_log_event/0
]).
-include("common.hrl").
-include("role.hrl").
-include("partner.hrl").
-include("secret_dun.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("arena.hrl").
-include("item.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-include_lib("game_assets.hrl").

%%获得事件名字 用于日志上报
get_name(Type) ->
    case Type of
        ?secret_dun_event_blank ->
            ?T("空事件");
        ?secret_dun_event_monster ->
            ?T("怪物");
        ?secret_dun_event_guard ->
            ?T("守卫");
        ?secret_dun_event_treasure ->
            ?T("宝箱");
        ?secret_dun_event_born ->
            ?T("出生点");
        ?secret_dun_event_billboard ->
            ?T("告示牌");
        ?secret_dun_event_gain ->
            ?T("获取道具");
        ?secret_dun_event_collective_reply ->
            ?T("复活泉");
        ?secret_dun_event_gateway ->
            ?T("传送门");
        ?secret_dun_event_loan_partner ->
            ?T("英雄租借");
        ?secret_dun_event_rand_reward ->
            ?T("奖励Npc");
        ?secret_dun_event_barrier ->
            ?T("可破坏障碍");
        ?secret_dun_event_switch ->
            ?T("开关");
        ?secret_dun_event_platform ->
            ?T("升降台");
        ?secret_dun_event_forever_barrier ->
            ?T("不可破坏障碍");
        ?secret_dun_event_select_buff ->
            ?T("可选buff列表");
        ?secret_dun_event_collective_reply2 ->
            ?T("复活祭坛");
        _ ->
            ?T("未知事件")
    end.

%%不用上报日志的事件类型
get_no_log_event() ->
    [?secret_dun_event_blank, ?secret_dun_event_born, ?secret_dun_event_billboard, ?secret_dun_event_gateway, ?secret_dun_event_switch, ?secret_dun_event_platform, ?secret_dun_event_forever_barrier].

%%隐藏格子
hide(SecretFloor = #secret_floor{tile_list = TileList}, GroupId, Index) ->
    {NewTileList, ChangeTileList} = do_hide(TileList, GroupId, [], [], Index),
    NewSecretFloor = SecretFloor#secret_floor{tile_list = NewTileList},
    {NewSecretFloor, ChangeTileList}.

%% 改变状态
change_status(Switch) ->
    case Switch of
        ?false ->
            ?true;
        ?true ->
            ?false;
        _ ->
            Switch
    end.

%% 改变升降台的状态
change_platform(SecretFloor = #secret_floor{tile_list = TileList}, PlatformIds) ->
    {NewTileList, ChangeTileList} = do_change_platform(TileList, PlatformIds, []),
    NewSecretFloor = SecretFloor#secret_floor{tile_list = NewTileList},
    {NewSecretFloor, ChangeTileList}.

%%执行对话事件
conversation(TileExt, Ext) ->
    case check_conversation(TileExt, Ext) of
        {false, Reason} ->
            {false, Reason};
        {QuestionId, Answer} ->
            case secret_dun_data:get_conversation(QuestionId) of
                AnswerList when is_list(AnswerList) ->
                    case lists:keyfind(Answer, 1, AnswerList) of
                        {_, RewardList} ->
                            RewardList;
                        _ ->
                            {false, ?T("没有配置奖励")}
                    end;
                _ ->
                    {false, ?T("没有配置奖励")}
            end
    end.


%%执行英雄恢复事件
collective_reply(_, [], PushList) ->
    {[], PushList};
collective_reply([], PartnerList, PushList) ->
    {PartnerList, PushList};
collective_reply([{revive, ReviveRadio, AddRadio} | Rest], PartnerList, PushList) ->
    {_MaxHpPartnerList, HurtPartnerList, DiedPartnerList} = filter_partner(PartnerList, [], [], []),
    case DiedPartnerList of
        [] ->
            case HurtPartnerList of
                [] ->
                    collective_reply(Rest, PartnerList, PushList);
                _ ->
                    case  lists:keysort(2, HurtPartnerList) of
                        [{PartnerId, HpRadio}| _] ->
                            NewPartner = {PartnerId, min(100, HpRadio + AddRadio)},
                            NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, NewPartner),
                            collective_reply(Rest, NewPartnerList, [NewPartner | PushList]);
                        _ ->
                            {false, ?T("没有英雄可选")}
                    end
            end;
        _ ->
            case util:rand_list(DiedPartnerList) of
                {PartnerId, HpRadio} ->
                    NewPartner = {PartnerId, min(100, HpRadio + ReviveRadio)},
                    NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, NewPartner),
                    collective_reply(Rest, NewPartnerList, [NewPartner | PushList]);
                _ ->
                    {false, ?T("没有英雄可选")}
            end
    end;
collective_reply([{all_add_hp, Radio} | Rest], PartnerList, PushList) ->
    {_MaxHpPartnerList, HurtPartnerList, _DiedPartnerList} = filter_partner(PartnerList, [], [], []),
        case HurtPartnerList of
            [] ->
                collective_reply(Rest, PartnerList, PushList);
            _ ->
                {NewPartnerList, AddPushList} = add_hp(HurtPartnerList, PartnerList, Radio, []),
                collective_reply(Rest, NewPartnerList, AddPushList ++ PushList)
        end;
collective_reply([_ | _Rest], _PartnerList, _) ->
    {false, ?T("没有该类型的恢复")};
collective_reply(_, _PartnerList, _) ->
    {false, ?T("参数错误")}.

%%获得竞技场机器人数据
do_match_by_power(MinPower, MaxPower, FightIds, RoleLev) ->
    Fun = ets:fun2ms(fun(R = #arena_role{power = Power}) when Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_role, Fun, 10) of
        {L1, _}  -> %% 根据条件搜索
            case [{ArenaId, ArenaName} || #arena_role{id = ArenaId, name = ArenaName} <- L1, not lists:member(ArenaId, FightIds)] of
                L2 = [_ | _] ->
                    filter_guard_max_arena_robot(L2, RoleLev);
                _ ->
                    false
            end;
        _ ->
            false
    end.

%%过滤掉极限养成的玩家和筛选出等级相近的玩家
filter_guard_max_arena_robot(L2, RoleLev) ->
    case util:rand_list(L2) of
        Select = {ArenaId, Name} when is_tuple(ArenaId) ->
            UpperLev = ?upper_limit_lev,
            LowLev = ?lower_limit_lev,
            case role_robot:get_role(ArenaId) of
                {ok, Robot = #role_robot{partners = Partners, lev = RobotLev}} when RobotLev >= (RoleLev - LowLev) andalso RoleLev =< (RoleLev + UpperLev) ->
                    #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
                    Fun = fun(#formation_pos{id = PId}) ->
                        Partner = #partner{} = lists:keyfind(PId, #partner.id, Partners),
                        Partner
                          end,
                    PList = [Fun(I) || I <- PosInfo],
                    AllPower = lists:sum([Power || #partner{power = Power} <- PList]),
                    RadioAllPower = AllPower * 0.6,
                    case lists:reverse(lists:keysort(#partner.power, PList)) of
                        [#partner{power = MaxPower} | _] when MaxPower =< RadioAllPower ->
                            {ok, ArenaId, Name};
                        _ ->
                            NewL2 = L2 -- [Select],
                            filter_guard_max_arena_robot(NewL2, RoleLev)
                    end;
                _ ->
                    NewL2 = L2 -- [Select],
                    filter_guard_max_arena_robot(NewL2, RoleLev)
            end;
        _ ->
            false
    end.


%%战斗接口
combat(Role, SecretDun, SecretFloor = #secret_floor{floor = Floor}, SecretTile = #secret_tile{index = Index}, Ext, EvtData = #evt_data{ext = DataExt}, Args) ->
    case check_combat([time, formation, partner, defend], Role, SecretDun, SecretFloor, SecretTile, Ext, #{ext => DataExt}) of
        {ok, AtkGroup0, DefendList, BFormationType, TarName, NewFormationType, NewHallowsId, PosInfo} ->
            FormationLev = formation_lib:get_formation_lev(Role, NewFormationType),
            AtkGroup = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, NewHallowsId) ++ AtkGroup0,
            CombatArgs = #{on_role_combat_end => {?MODULE, combat_over, [{Floor, Index, Ext, EvtData, Args}]}
                ,formation => [{?COMBAT_GROUP_A, NewFormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}]
                ,target_role_name => TarName
                ,ext_args => [{is_show_panel, true}]},
            case combat_lib:start_combat(Role, ?COMBAT_TYPE_SECRET_DUN, AtkGroup, [DefendList], CombatArgs) of
                {ok, _CombatPid} ->
                    NewSecretDun = SecretDun#m_secret_dun{formation = {NewFormationType, PosInfo, NewHallowsId}},
                    {ok, Role, NewSecretDun, SecretFloor, SecretTile};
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
combat_over(Role = #role{m_secret_dun = #m_secret_dun{dun_id = 0}}, _, _, _) ->
    {ok, Role};
combat_over(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList}, m_secret_dun = SecretDun = #m_secret_dun{floor_list = FloorList, partners_hp_radio = PartnerRadio, load_partners = LoadPartners, dun_ids = DunIds}},
    #combat_result{result = ?COMBAT_RESULT_WIN, a_stat_info = ARemainHp, b_stat_info = BRemainHp, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Floor, Index, Ext, EvtData, Args}) ->
    case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
        SecretFloor = #secret_floor{tile_list = TileList} ->
            case lists:keyfind(Index, #secret_tile.index, TileList) of
                SecretTile = #secret_tile{defend_radio = DefendRadio} ->
                    NewDefendRadio = merge_target_hp(BRemainHp, DefendRadio),
                    NewPartnerRadio = merge_partner_hp(ARemainHp, RoleId, PartnerRadio),
                    NewSecretTile = SecretTile#secret_tile{defend_radio = NewDefendRadio},
                    NewSecretDun = SecretDun#m_secret_dun{partners_hp_radio = NewPartnerRadio},
                    case secret_dun_evt:action(Role, NewSecretDun, SecretFloor, NewSecretTile, Ext, EvtData, [delete, reward, add_val, exchange], Args#{flag => ?true}) of
                        {ok, NewRole} ->
                            BestPartnerId =
                                case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                                    [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                                    _ -> 0
                                end,
                            {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
                            case BestPartnerId >= 100000 of
                                true ->
                                    LoadId = erlang:trunc(BestPartnerId / 100000),
                                    case lists:keyfind(LoadId, #load_partner.pos, LoadPartners) of
                                        #load_partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                            {0, Bid, Lev, Star, UseSkin};
                                        _ ->
                                            {0, 0, 0, 0, 0}
                                    end;
                                _ ->
                                    case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
                                        #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                            {BestPartnerId, Bid, Lev, Star, UseSkin};
                                        _ ->
                                            {BestPartnerId, 0, 0, 0, 0}
                                    end
                            end,
                            PushRewardList = get_combat_reward_list(EvtData, Role, DunIds),
                            secret_dun:push(NewRole, 23110, {Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, PushRewardList, Index}),
                            secret_dun:push(NewRole, 23119, NewPartnerRadio),
                            {ok, NewRole};
                        _ ->
                            {ok, Role}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
combat_over(Role = #role{id = RoleId, partner_bag = #partner_bag{partner_list = PartnerList}, m_secret_dun = SecretDun = #m_secret_dun{dun_id = DunId, floor_list = FloorList, partners_hp_radio = PartnerRadio, load_partners = LoadPartners, dun_ids = DunIds}},
    #combat_result{a_stat_info = ARemainHp, b_stat_info = BRemainHp, total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics},
    #combat{target_role_name = TargetName}, {Floor, Index, Ext, EvtData = #evt_data{type = Type, id = EvtId, group_id = GroupId}, Args}) ->
    case lists:keyfind(Floor, #secret_floor.floor, FloorList) of
        SecretFloor = #secret_floor{tile_list = TileList} ->
            case lists:keyfind(Index, #secret_tile.index, TileList) of
                SecretTile = #secret_tile{defend_radio = DefendRadio} ->
                    NewDefendRadio = merge_target_hp(BRemainHp, DefendRadio),
                    NewSecretTile = SecretTile#secret_tile{defend_radio = NewDefendRadio},
                    NewPartnerRadio = merge_partner_hp(ARemainHp, RoleId, PartnerRadio),
                    NewSecretDun = SecretDun#m_secret_dun{partners_hp_radio = NewPartnerRadio},
                    case check_all_dead(BRemainHp) of
                        true ->
                            case secret_dun_evt:action(Role, NewSecretDun, SecretFloor, NewSecretTile, Ext, EvtData, [delete, reward, add_val, exchange], Args#{flag => ?true}) of
                                {ok, NewRole} ->
                                    BestPartnerId =
                                        case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                                            [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                                            _ -> 0
                                        end,
                                    {BestPartnerId1, Bid1, Lev1, Star1, UseSkin1} =
                                        case BestPartnerId of
                                            {LoadId, _} ->
                                                case lists:keyfind(LoadId, #load_partner.pos, LoadPartners) of
                                                    #load_partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                                        {0, Bid, Lev, Star, UseSkin};
                                                    _ ->
                                                        {0, 0, 0, 0, 0}
                                                end;
                                            _ ->
                                                case lists:keyfind(BestPartnerId, #partner.id, PartnerList) of
                                                    #partner{bid = Bid, lev = Lev, star = Star, use_skin = UseSkin} ->
                                                        {BestPartnerId, Bid, Lev, Star, UseSkin};
                                                    _ ->
                                                        {BestPartnerId, 0, 0, 0, 0}
                                                end
                                        end,
                                    PushRewardList = get_combat_reward_list(EvtData, Role, DunIds),
                                    secret_dun:push(NewRole, 23110, {Dps, BestPartnerId1, Bid1, Lev1, Star1, UseSkin1, TargetName, HurtStatistics, PushRewardList, Index}),
                                    secret_dun:push(NewRole, 23119, NewPartnerRadio),
                                    {ok, NewRole};
                                _ ->
                                    {ok, Role}
                            end;
                        _ ->
                            NewTileList = lists:keyreplace(Index, #secret_tile.index, TileList, NewSecretTile),
                            NewSecretFloor = SecretFloor#secret_floor{tile_list = NewTileList},
                            NewFloorList = lists:keyreplace(Floor, #secret_floor.floor, FloorList, NewSecretFloor),
                            NewSecretDun1 = NewSecretDun#m_secret_dun{floor_list = NewFloorList},
                            NewRole = Role#role{m_secret_dun = NewSecretDun1},
                            secret_dun:push(NewRole, 23119, NewPartnerRadio),
                            TypeLogName = secret_dun_evt_lib:get_name(Type),
                            log:save(join, {NewRole, ?LS("位面探险事件参与"), util:fbin(?LS("~ts-~w-~w"), [TypeLogName, DunId, Floor])}),
                            log:save(task, {NewRole, 0, EvtId, util:fbin(?LS("~w-~w-~ts"), [DunId, Floor, TypeLogName]), 102, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                            log:save(task, {NewRole, 2, EvtId, util:fbin(?LS("~w-~w-~ts"), [DunId, Floor, TypeLogName]), 102, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                            case GroupId > 0 of
                                true ->
                                    log:save(task, {NewRole, 0, DunId * 1000000 + Floor * 1000 + GroupId, util:fbin(?LS("~w-~w-~w"), [DunId, Floor, GroupId]), 104, ?LS("位面探险事件"), ?LS("位面探险事件")}),
                                    log:save(task, {NewRole, 2, DunId * 1000000 + Floor * 1000 + GroupId, util:fbin(?LS("~w-~w-~w"), [DunId, Floor, GroupId]), 104, ?LS("位面探险事件"), ?LS("位面探险事件")});
                                _ ->
                                    ok
                            end,
                            {ok, NewRole}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end;
combat_over(Role, _, _, _) ->
    {ok, Role}.

%%执行猜拳事件
%%guess(Ext) ->
%%    case lists:keyfind(?secret_dun_proto23104_3, 1, Ext) of
%%        {_, Choice} ->
%%            SystemChoice = util:rand_list([?secret_dun_fist, ?secret_dun_cloth, ?secret_dun_scissor]),
%%            Result =
%%                case SystemChoice =:= Choice of
%%                    true ->
%%                        ?secret_dun_deuce;
%%                    _ when (Choice =:= ?secret_dun_fist andalso SystemChoice =:= ?secret_dun_scissor) orelse
%%                        (Choice =:= ?secret_dun_cloth andalso SystemChoice =:= ?secret_dun_fist) orelse
%%                        (Choice =:= ?secret_dun_scissor andalso SystemChoice =:= ?secret_dun_cloth) ->
%%                        ?secret_dun_win;
%%                    _ ->
%%                        ?secret_dun_lose
%%                end,
%%            {Result, Choice, SystemChoice};
%%        _ ->
%%            {false, ?T("参数错误")}
%%    end.

%%执行答题事件
%%answer(TileExt, Ext) ->
%%    case check_answer(TileExt, Ext) of
%%        {QuestionId, Answer} ->
%%            case secret_dun_data:get_answer(QuestionId) of
%%                AnswerList when is_list(AnswerList) ->
%%                    case lists:keyfind(Answer, 1, AnswerList) of
%%                        {_, RewardList} ->
%%                            RewardList;
%%                        _ ->
%%                            {false, ?T("没有配置奖励")}
%%                    end;
%%                _ ->
%%                    {false, ?T("没有配置奖励")}
%%            end;
%%        {false, Reason} ->
%%            {false, Reason}
%%    end.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%%给英雄加血量
add_hp([], PartnerList, _, AddPushList) ->
    {PartnerList, AddPushList};
add_hp([{PartnerId, HpRadio} | Rest], PartnerList, Radio, AddPushList) ->
    Partner = {PartnerId, min(100, HpRadio + Radio)},
    NewPartnerList = lists:keyreplace(PartnerId, 1, PartnerList, Partner),
    add_hp(Rest, NewPartnerList, Radio, [Partner | AddPushList]);
add_hp(_, PartnerList, _, AddPushList) ->
    {PartnerList, AddPushList}.

%%过滤英雄{满血英雄，受伤英雄，死亡英雄}
filter_partner([], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    {MaxHpPartnerList, HurtPartnerList, DiedPartnerList};
filter_partner([Partner = {_, 0} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    filter_partner(Rest, MaxHpPartnerList, HurtPartnerList, [Partner | DiedPartnerList]);
filter_partner([Partner = {_, Radio} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList) when Radio < 100 ->
    filter_partner(Rest,  MaxHpPartnerList, [Partner | HurtPartnerList], DiedPartnerList);
filter_partner([Partner = {_, _} | Rest], MaxHpPartnerList, HurtPartnerList, DiedPartnerList)->
    filter_partner(Rest, [Partner | MaxHpPartnerList], HurtPartnerList, DiedPartnerList);
filter_partner(_, MaxHpPartnerList, HurtPartnerList, DiedPartnerList) ->
    {MaxHpPartnerList, HurtPartnerList, DiedPartnerList}.

%%检查答题事件
%%check_answer(TileExt, Ext) ->
%%    case TileExt of
%%        [QuestionId | _] ->
%%            case lists:keyfind(?secret_dun_proto23104_1, 1, Ext) of
%%                {_, QuestionId} ->
%%                    case lists:keyfind(?secret_dun_proto23104_2, 1, Ext) of
%%                        {_, Answer} ->
%%                            {QuestionId, Answer};
%%                        _ ->
%%                            {false, ?T("答案参数错误")}
%%                    end;
%%                _ ->
%%                    {false, ?T("题目参数错误")}
%%            end;
%%        _ ->
%%            {false, ?T("没有题目")}
%%    end.

%%检查对话事件
check_conversation(TileExt, Ext) ->
    case TileExt of
        [QuestionId | _] ->
            case lists:keyfind(?secret_dun_proto23104_5, 1, Ext) of
                {_, Answer, _} ->
                    {QuestionId, Answer};
                _ ->
                    {false, ?T("答案参数错误")}
            end;
        _ ->
            {false, ?T("没有题目")}
    end.
%%解析客户端战斗数据
get_pos_info([], OldPosInfo, OldSpecialPosInfo, OldFormationPos) ->
    {OldPosInfo, OldSpecialPosInfo, OldFormationPos};
get_pos_info([{?secret_dun_proto23104_8, PartnerPos, PartnerId} | Rest], OldPosInfo, OldSpecialPosInfo, OldFormationPos) ->
    get_pos_info(Rest, [{PartnerPos, PartnerId} | OldPosInfo], [{?secret_dun_combat_partner_own, PartnerPos, PartnerId} | OldSpecialPosInfo], [{PartnerPos, PartnerId, 0} | OldFormationPos]);
get_pos_info([{?secret_dun_proto23104_11, PartnerPos, PartnerId} | Rest], OldPosInfo, OldSpecialPosInfo, OldFormationPos) ->
    get_pos_info(Rest, [{PartnerPos, PartnerId} | OldPosInfo], [{?secret_dun_combat_partner_loan, PartnerPos, PartnerId} | OldSpecialPosInfo], [{PartnerPos, PartnerId, 1} | OldFormationPos]);
get_pos_info([_ | Rest], OldPosInfo, OldSpecialPosInfo, OldFormationPos) ->
    get_pos_info(Rest, OldPosInfo, OldSpecialPosInfo, OldFormationPos);
get_pos_info(_, OldPosInfo, OldSpecialPosInfo, OldFormationPos) ->
    {OldPosInfo, OldSpecialPosInfo, OldFormationPos}.

%%检查战斗条件
check_combat([], _, _, _, _, _, #{atk_grop := AtkGroup, defend_list := DefendList, bformation_type := BFormationType, tarname := TarName,
    formation_type := NewFormationType, hallows_id := NewHallowsId, formation_pos := FormationPos}) ->
    {ok, AtkGroup, DefendList, BFormationType, TarName, NewFormationType, NewHallowsId, FormationPos};
check_combat([time | Rest], Role, SecretDun, SecretFloor, SecretTile, Ext, Args) ->
    NextUpdateUnixtime = secret_dun:get_next_update_unixtime(),
    Now = date:unixtime(),
    case Now =< (NextUpdateUnixtime - 600) of
        true ->
            check_combat(Rest, Role, SecretDun, SecretFloor, SecretTile, Ext, Args);
        _ ->
            {false, ?T("本轮位面探险已关闭，不能继续战斗，请等待下次重置")}
    end;
check_combat([formation | Rest], Role, SecretDun, SecretFloor, SecretTile, Ext, Args) ->
    %%战斗阵法
    NewFormationType =
        case lists:keyfind(?secret_dun_proto23104_6, 1, Ext) of
            {_, FormationType, _} ->
                FormationType;
            _ ->
                1
        end,
    %%神器信息
    NewHallowsId =
        case lists:keyfind(?secret_dun_proto23104_7, 1, Ext) of
            {_, HallowsId, _} ->
                HallowsId;
            _ ->
                0
        end,

    {PosInfo, SpecialPosInfo, FormationPos} = get_pos_info(Ext, [], [], []),
    FightPos = formation_lib:gen_fight_pos(PosInfo, NewFormationType),
    case secret_dun:check_formation_pos_info(Role, NewFormationType, FormationPos, NewHallowsId) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_combat(Rest, Role, SecretDun, SecretFloor, SecretTile, Ext, Args#{formation_type => NewFormationType, hallows_id => NewHallowsId, pos_info => SpecialPosInfo, fight_pos => FightPos, formation_pos => FormationPos})
    end;
check_combat([partner | Rest], Role, SecretDun, SecretFloor, SecretTile, Ext, Args = #{pos_info := PosInfo, fight_pos := FightPos}) ->
    case get_partner(Role, SecretDun, PosInfo, FightPos, [], []) of
        {ok, AtkGroup} ->
            check_combat(Rest, Role, SecretDun, SecretFloor, SecretTile, Ext, Args#{atk_grop => AtkGroup});
        {false, Reason} ->
            {false, Reason}
    end;
check_combat([defend | Rest], Role, SecretDun, SecretFloor, SecretTile = #secret_tile{ext = [DefendInformation], defend_radio = DefendRadio}, Ext, Args = #{ext := DataExt}) ->
    case get_fight_robot(Role, DefendInformation, DataExt) of
        {FormationType, Name, FOL0} ->
            DefendList = combat_lib:init_fight_object_hp(FOL0, DefendRadio),
            check_combat(Rest, Role, SecretDun, SecretFloor, SecretTile, Ext, Args#{defend_list => DefendList, bformation_type => FormationType, tarname => Name});
        {false, Reason} ->
            {false, Reason}
    end;
check_combat(_, _, _, _, _, _, _) ->
    {false, ?T("战斗参数错误")}.

%%得到战斗怪物数据
get_fight_robot(_Role = #role{m_secret_dun = #m_secret_dun{dun_power = MaxPower}}, {FightId, Name}, DataExt) when is_tuple(FightId) ->
    case role_robot:get_role(FightId) of
        {ok, Robot = #role_robot{id = RoleId, partners = PL}} ->
            #formation_sys{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
            BFightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
            BFightPos1 = [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0],
            Radio1 =
            case lists:keyfind(group, 1, DataExt) of
                {group, GroupId} ->
                    case secret_dun_data:get_guard_ext({GroupId, MaxPower}) of
                        NewDataExt when is_list(NewDataExt) ->
                            case lists:keyfind(strength, 1, NewDataExt) of
                                {strength, Radio} ->
                                    Radio;
                                _ ->
                                    1000
                            end;
                        _ ->
                            1000
                    end;
                _ ->
                    1000
            end,
            Fun =
                fun({Pos, Id}) ->
                    case lists:keyfind(Id, #partner.id, PL) of
                        P = #partner{all_attr = AllAttr} ->
                            NAttr = base_ratio(Radio1, AllAttr),
                            NewP = P#partner{all_attr = NAttr},
                            Obj = partner_lib:gen_fight_object(Robot, undefined, NewP, combat_lib:is_leader(Pos), RoleId, ?true),
                            {true, Obj#fight_object{pos = Pos}};
                        _ -> false
                    end
                end,
            DefListTT =  lists:filtermap(Fun, BFightPos1),
            {FormationType, Name, sprite_tree:gen_fight_object(Robot) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ DefListTT};
        _ ->
            {false, ?T("守护数据有变换，请重新挑战")}
    end;
get_fight_robot(_Role = #role{m_secret_dun = #m_secret_dun{dun_power = MaxPower}}, {FightId, Name, FormationType, PosInfo, HallowsId, Partners, SpriteLev, SpriteBreakLev, Sprites}, DataExt) when is_tuple(FightId) ->
    case role_robot:get_role(FightId) of
        {ok, Robot = #role_robot{id = RoleId}} ->
            #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
            Fun = fun(FormationPos) ->
                to_formation_fight_info(FormationPos, FightPos)
                  end,
            BFightPos = lists:filtermap(Fun, PosInfo),
            BFightPos1 = [{Pos, PId} || #formation_fight_info{fight_pos = Pos, id = PId} <- BFightPos, PId > 0],
            Radio1 =
                case lists:keyfind(group, 1, DataExt) of
                    {group, GroupId} ->
                        case secret_dun_data:get_guard_ext({GroupId, MaxPower}) of
                            NewDataExt when is_list(NewDataExt) ->
                                case lists:keyfind(strength, 1, NewDataExt) of
                                    {strength, Radio} ->
                                        Radio;
                                    _ ->
                                        1000
                                end;
                            _ ->
                                1000
                        end;
                    _ ->
                        1000
                end,
            Fun1 =
                fun({Pos, Id}) ->
                    case lists:keyfind(Id, #partner.id, Partners) of
                        P = #partner{all_attr = AllAttr} ->
                            NAttr = base_ratio(Radio1, AllAttr),
                            NewP = P#partner{all_attr = NAttr},
                            Obj = partner_lib:gen_fight_object(Robot, undefined, NewP, combat_lib:is_leader(Pos), RoleId, ?true),
                            {true, Obj#fight_object{pos = Pos}};
                        _ -> false
                    end
                end,
            DefListTT =  lists:filtermap(Fun1, BFightPos1),
            {FormationType, Name, sprite_tree:gen_robot_fight_object(SpriteLev, SpriteBreakLev, Sprites) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ DefListTT};
        _ ->
            {false, ?T("怪物数据有变换，请重新挑战")}
    end;
get_fight_robot(_Role,  {FightId, Name, FormationType, _PosInfo, {HallowsId, HallowsStep, HallowsSkill}, Partners, SpriteLev, SpriteBreakLev, Sprites}, DataExt) when is_integer(FightId) ->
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
get_fight_robot(Role, {FightId, Name}, _) when is_integer(FightId) ->
    #{formation := FormationType} = robot:get(Role, FightId, #{max_num => 5}),
    FOL0 = robot:gen_fight_objects(Role, FightId, #{max_num => 5},  {1, <<>>}),
    {FormationType, Name, FOL0};
get_fight_robot(_, _, _) ->
    {false, ?T("没有战斗怪物")}.

%%得到伙伴战斗数据
get_partner(_, _, [], _, _, AtkGroup) ->
    {ok, AtkGroup};
get_partner(Role, SecretDun = #m_secret_dun{partners_hp_radio = PartnerRadio, buffs = Buffs}, [{?secret_dun_combat_partner_own, Pos, PartnerId} | Rest], FightPos, OldBids, OldAtkGroup) ->
    {LimitLev, LimitStar, LimitBreak} = ?filter_condition,
    case partner_lib:get_partner(Role, PartnerId) of
        false ->
            get_partner(Role, SecretDun, Rest, FightPos, OldBids, OldAtkGroup);
        #partner{end_time = EndTime} when EndTime =/= 0 ->
            {false, ?T("赋能英雄无法参与战斗")};
        Partner = #partner{bid = Bid, lev = Lev, star = Star, break_lev = BreakLev} when Lev >= LimitLev, Star >= LimitStar, BreakLev >= LimitBreak ->
            case lists:member(Bid, OldBids) of
                false ->
                    BuffSkillPartner = add_buff_skill(Partner, Buffs),
                    FO1 = partner_lib:gen_fight_object(Role, BuffSkillPartner, combat_lib:is_leader(Pos)),
                    #formation_fight_info{fight_pos = PartnerFightPos} = lists:keyfind(Pos, #formation_fight_info.pos, FightPos),
                    FO2 = FO1#fight_object{pos = PartnerFightPos},
                    FO3 = #fight_object{hp_max = HpMax} = add_buff_attr(FO2, Buffs),
                    case lists:keyfind(PartnerId, 1, PartnerRadio) of
                        {_, 0} ->
                            {false, ?T("上阵了已阵亡的英雄")};
                        {PartnerId, HpPer} ->
                            get_partner(Role, SecretDun, Rest, FightPos, [Bid | OldBids], [FO3#fight_object{hp = round(HpPer * HpMax / 100)} | OldAtkGroup]);
                        _ ->
                            get_partner(Role, SecretDun, Rest, FightPos, [Bid | OldBids], [FO3 | OldAtkGroup])
                    end;
                _ ->
                    {false, ?T("不能上阵重复英雄")}
            end;
        _ ->
            {false, ?T("大于50级的英雄才可参战该玩法")}
    end;
get_partner(Role, SecretDun = #m_secret_dun{partners_hp_radio = PartnerRadio, load_partners = LoadPartnerList, buffs = Buffs}, [{?secret_dun_combat_partner_loan, Pos, PartnerId} | Rest], FightPos, OldBids, OldAtkGroup) ->
    case lists:keyfind(PartnerId, #load_partner.pos, LoadPartnerList) of
        false ->
            get_partner(Role, SecretDun, Rest, FightPos, OldBids, OldAtkGroup);
        #load_partner{bid = Bid, lev = Lev, star = Star, break_lev = BreakLev, pos = LoadPos, use_skin = UseSkin, all_attr = AllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills,
            set_skills = SetSkills, eqms = EqmData, artifacts = Artifacts, holy_eqm = HolyEqm, end_time = EndTime, dower_skill = DowerSkill} ->
            case lists:member(Bid, OldBids) of
                false ->
                    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
                    P0 = partner:init_partner(Role, BaseData, LoadPos * 100000),
                    P1 = partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, break_lev = BreakLev, use_skin = UseSkin}),
                    Eqm = [#item{id = ItemId, base_id = ItemBid, type = ItemType} || {ItemId, ItemBid, ItemType} <- EqmData],
                    NewArtifacts = [{APos, item_ver:do(I, #{})}  || {APos, I} <- Artifacts],
                    NewHolyEqm = [item_ver:do(I, #{}) || I <- HolyEqm],
                    BuffSkillPartner = P1#partner{all_attr = AllAttr, base_attr = BaseAttr, skills = Skills, break_skills = BreakSkills, set_skills = SetSkills, eqm = Eqm, artifacts = NewArtifacts, holy_eqm = NewHolyEqm, end_time = EndTime, dower_skill = DowerSkill},
                    P2 = add_buff_skill(BuffSkillPartner, Buffs),
                    P3 = partner_lib:calc_power(P2),
                    FO1 = partner_lib:gen_fight_object({PartnerId, <<>>}, self(), P3, combat_lib:is_leader(Pos), {PartnerId, <<>>}, ?false),
                    #formation_fight_info{fight_pos = PartnerFightPos} = lists:keyfind(Pos, #formation_fight_info.pos, FightPos),
                    FO2 = FO1#fight_object{pos = PartnerFightPos},
                    FO3 = #fight_object{hp_max = HpMax} = add_buff_attr(FO2, Buffs),
                    case lists:keyfind({PartnerId, <<>>}, 1, PartnerRadio) of
                        {_, 0} ->
                            {false, ?T("上阵了已阵亡的英雄")};
                        {{PartnerId, <<>>}, HpPer} ->
                            get_partner(Role, SecretDun, Rest, FightPos, [Bid | OldBids], [FO3#fight_object{hp = round(HpPer * HpMax / 100)} | OldAtkGroup]);
                        _ ->
                            get_partner(Role, SecretDun, Rest, FightPos, [Bid | OldBids], [FO3 | OldAtkGroup])
                    end;
                _ ->
                    {false, ?T("不能上阵重复英雄")}
            end;
        _ ->
            {false, ?T("大于50级的英雄才可参战该玩法")}
    end;
get_partner(_, _, _, _, _, _) ->
    {false, ?T("参数错误")}.

%%战斗之前给英雄加Buff属性
add_buff_attr(FO,  []) ->
    FO;
add_buff_attr(FO = #fight_object{camp_type = CampType, object_bid = BaseId, career = CareerType}, [BuffId | Rest]) ->
    case secret_dun_data:get_buff(BuffId) of
        {Range, Effect} ->
            AttrIds = [AttrId || {attr, AttrId} <- Effect],
            case AttrIds of
                [] ->
                    add_buff_attr(FO, Rest);
                _ ->
                    Flag =
                        case Range of
                            [] ->
                                ?true;
                            [{career_type, CareerType}] ->
                                ?true;
                            [{camp_type, CampType}] ->
                                ?true;
                            [{partner, BaseId}] ->
                                ?true;
                            _ ->
                                ?false
                        end,
                    case Flag of
                        ?true ->
                            FO1 = get_att_FO(FO, AttrIds),
                            add_buff_attr(FO1, Rest);
                        _ ->
                            add_buff_attr(FO, Rest)
                    end
            end;
        _ ->
            add_buff_attr(FO, Rest)
    end;
add_buff_attr(FO,  _) ->
    FO.

%%给战斗单位加buff属性
get_att_FO(FO, []) ->
    FO;
get_att_FO(FO, [AttrId | Rest]) ->
    case secret_dun_data:get_buff_attr(AttrId) of
        AttrList when is_list(AttrList) ->
            FO1 = combat_lib:add_base_attr(FO, AttrList),
            get_att_FO(FO1, Rest);
        _ ->
            get_att_FO(FO, Rest)
    end;
get_att_FO(FO, _) ->
    FO.


%%战斗之前给英雄加Buff被动技能
add_buff_skill(Partner, []) ->
    Partner;
add_buff_skill(Partner = #partner{camp_type = CampType, bid = BaseId, type = CareerType, set_skills = SetSkills}, [BuffId | Rest]) ->
    case secret_dun_data:get_buff(BuffId) of
        {Range, Effect} ->
            SkillIds = [SkillId || {skill, SkillId} <- Effect],
            case SkillIds of
                [] ->
                    add_buff_skill(Partner, Rest);
                _ ->
                    Flag =
                        case Range of
                            [] ->
                                ?true;
                            [{career_type, CareerType}] ->
                                ?true;
                            [{camp_type, CampType}] ->
                                ?true;
                            [{partner, BaseId}] ->
                                ?true;
                            _ ->
                                ?false
                        end,
                    case Flag of
                        ?true ->
                            NewPartner = Partner#partner{set_skills = SkillIds ++ SetSkills},
                            add_buff_skill(NewPartner, Rest);
                        _ ->
                            add_buff_skill(Partner, Rest)
                    end
            end;
        _ ->
            add_buff_skill(Partner, Rest)
    end;
add_buff_skill(Partner, _) ->
    Partner.



%% @doc 合并伙伴血量
merge_partner_hp([], _RoleId, PartnerRadio) ->
    PartnerRadio;
merge_partner_hp([#{master_id := RoleId, object_id := PId, hp := Hp, hp_max := HpMax} | T], RoleId, PartnerRadio) ->
    merge_partner_hp(T, RoleId, lists:keystore(PId, 1, PartnerRadio, {PId, util:ceil(Hp * 100 / HpMax)}));
merge_partner_hp([#{master_id := MasterId, hp := Hp, hp_max := HpMax} | T], RoleId, PList) ->
    merge_partner_hp(T, RoleId, lists:keystore(MasterId, 1, PList, {MasterId, util:ceil(Hp * 100 / HpMax)}));
merge_partner_hp([_ | T], RoleId, PList) ->
    merge_partner_hp(T, RoleId, PList);
merge_partner_hp(_, _, PList) ->
    PList.

%% 合并对方血量
merge_target_hp([], PList) ->
    PList;
merge_target_hp([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], PList) ->
    merge_target_hp(T, lists:keystore(PId, 1, PList, {PId, util:ceil(Hp * 100 / HpMax)})).

%% 检查是否都死了
check_all_dead([]) ->
    true;
check_all_dead([#{hp := 0} | T]) ->
    check_all_dead(T);
check_all_dead(_) ->
    false.

%%执行转换升降台的状态
do_change_platform(TileList, [], ChangeTileList) ->
    {TileList, ChangeTileList};
do_change_platform(TileList, [EvtId | Rest], ChangeTileList) ->
    {NewTileList, NewChangeTileList} = do_change_platform1(TileList, EvtId, [], ChangeTileList),
    do_change_platform(NewTileList, Rest, NewChangeTileList);
do_change_platform(TileList, _, ChangeTileList) ->
    {TileList, ChangeTileList} .
do_change_platform1([], _, OldTileList, ChangeTileList) ->
    {OldTileList, ChangeTileList};
do_change_platform1([SecretTile = #secret_tile{evtid = EvtId, platform = Platform} | Rest], EvtId, OldTileList, ChangeTileList) ->
    NewPlatform = change_status(Platform),
    NewSecretTile = SecretTile#secret_tile{platform = NewPlatform},
    do_change_platform1(Rest, EvtId, [NewSecretTile | OldTileList], [NewSecretTile | ChangeTileList]);
do_change_platform1([SecretTile | Rest], EvtId, OldTileList, ChangeTileList) ->
    do_change_platform1(Rest, EvtId, [SecretTile | OldTileList], ChangeTileList);
do_change_platform1(TileList, _, OldTileList, ChangeTileList) ->
    {TileList ++ OldTileList, ChangeTileList}.

%%执行隐藏格子
do_hide([], _, OldTileList, ChangeTileList, _) ->
    {OldTileList, ChangeTileList};
do_hide([SecretTile = #secret_tile{index = Index} | Rest], GroupId, OldTileList, ChangeTileList, Index) ->
    do_hide(Rest, GroupId, [SecretTile | OldTileList], ChangeTileList, Index);
do_hide([SecretTile = #secret_tile{evtid = EvtId} | Rest], GroupId, OldTileList, ChangeTileList, Index) ->
    case secret_dun_data:get_group(EvtId) of
        GroupId ->
            NewSecretTile = SecretTile#secret_tile{is_hide = ?true},
            do_hide(Rest, GroupId, [NewSecretTile | OldTileList], [NewSecretTile | ChangeTileList], Index);
        _ ->
            do_hide(Rest, GroupId, [SecretTile | OldTileList], ChangeTileList, Index)
    end;
do_hide(TileList, _, OldTileList, ChangeTileList, _) ->
    {TileList ++ OldTileList, ChangeTileList}.

%%属性加成
base_ratio(Ratio, Attr) ->
    Attr#attr{
        atk                      = util:round(Attr#attr.atk                  * Ratio / 1000),
        hp_max                   = util:round(Attr#attr.hp_max               * Ratio / 1000)
    }.

%%获得战斗结束推送物品
get_combat_reward_list(#evt_data{win_reward_list = WinRewardIds}, Role, DunIds) ->
    ItemsList = do_get_combat_reward_list(WinRewardIds, Role, DunIds, []),
    ItemsList.
do_get_combat_reward_list([], _, _, ItemsList) ->
    ItemsList;
do_get_combat_reward_list([Id | Rest], Role, DunIds, ItemsList) ->
    case secret_dun_data:get_reward(Id) of
        {?secret_dun_reward_item, RewardList, IsAddFlag} when is_list(RewardList) ->
            AddRadio = get_add_radio(IsAddFlag, DunIds),
            NewRewardList = [{BaseId, round(Num * AddRadio)} || {BaseId, Num} <- RewardList],
            NewItems = case secret_dun:is_open_holiday(Role) of
                           1 ->
                               AddItems = [{ItemId1, util:ufloor(Num1 * 0.1)} ||{ItemId1, Num1} <- NewRewardList, ItemId1 =:= ?assets_expedition_medal],
                               item_lib:merge(AddItems, NewRewardList);
                           _ ->
                               NewRewardList
                       end,
            do_get_combat_reward_list(Rest, Role, DunIds, NewItems ++ ItemsList);
        _ ->
            do_get_combat_reward_list(Rest, Role, DunIds, ItemsList)
    end;
do_get_combat_reward_list(_, _, _, ItemsList) ->
    ItemsList.


%%得到通关加成比例
get_add_radio(?true, DunIds) ->
    AllRadio = get_all_add_radio(DunIds, 0),
    (1000 + AllRadio) / 1000;
get_add_radio(_, _) ->
    1.
%%得到通关加成比例
get_all_add_radio([], AllRadio) ->
    AllRadio;
get_all_add_radio([Id | Rest], OldAllRadio) ->
    case secret_dun_data:get_pass_radio(Id) of
        AddRadio when is_integer(AddRadio) ->
            get_all_add_radio(Rest, AddRadio + OldAllRadio);
        _ ->
            get_all_add_radio(Rest, OldAllRadio)
    end;
get_all_add_radio(_, AllRadio) ->
    AllRadio.

%%转换成战斗位置
to_formation_fight_info({0, _PId}, _FightPos) ->
    false;
to_formation_fight_info({Pos, PId}, FightPos) ->
    Pos1 = list_util:keyfind(Pos, FightPos),
    {true, #formation_fight_info{
        pos = Pos
        ,fight_pos = Pos1
        ,id = PId
    }}.