%%----------------------------------------------------
%% 开学BOSS
%%
%% @author 
%%----------------------------------------------------
-module(holiday_term_begins_boss).
-export([
    combat/1
    ,combat_over/4
    ,auto_combat/1
    ,buy/2
    ,rank_roleid/1
    ,rank_role/1
    ,get_role/1
    ,cluster_get_role/1
    ,roleid_rank_per/1
    ,cluster_roleid_rank_per/1
    ,cluster_list_rank/1
    ,list_rank/1
    ,max_rank/0
    ,cluster_max_rank/0
    ,rank_dps/1
    ,cluster_rank_dps/1
    ,send_info/3
    ,send_call/3
]).
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("holiday_term_begins.hrl").
-include("holiday.hrl").
-include("unit.hrl").
-include("formation.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("avatar.hrl").
-include("guild.hrl").
-include("trigger.hrl").
-include("cluster.hrl").

%% 战斗发起
-spec combat(#role{}) -> {ok, #role{}} | {false, bitstring()}.
combat(Role = #role{lev = Lev, m_holiday_term_begins = #m_holiday_term_begins{order_endtime = OrderEndTime, boss_endtime = BossEndTime}}) ->
    Now = date:unixtime(),
    case holiday_lib:get_open_holiday(Role, [?hd_7008_func_term_begins, ?hd_97008_func_term_begins, ?hd_997008_func_term_begins]) of
        #holiday{} when (Now < BossEndTime andalso Now >= OrderEndTime) ->
            Loss = format:val_to_loss([{holiday_term_begins_data:get_const(ticket_item_id),1}], boss_fight),
            case role_gain:do(Role, Loss) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    case holiday_term_begins_mgr:get_boss(0) of
                        #holiday_term_begins_boss{boss_id = BossId, unit_id = UnitId, boss_hp = BossHp, buff_lev = BuffLev, reward = Reward} ->
                            #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_BOSS),
                            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
                            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                            AtkGroup1 = combat_lib:gen_fight_objects(Role, FightPos),
                            BuffAttrs = [{dam, 10 * BuffLev}],  %% 每层BUFF增加伤害5%
                            AtkGroup2 = [combat_lib:add_base_attr(FO, BuffAttrs) || FO <- AtkGroup1],
                            AtkGroup = hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup2 ++ sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_HOLIDAY_TERM_BEGINS_BOSS),
                            case unit_data:get(UnitId) of
                                #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} ->
                                    case unit_monster:gen_fight_objects(Lev, UnitId) of
                                        [DefendListT | _] ->
                                            Fun = fun(FO = #fight_object{object_bid = Bid}, Acc) ->
                                                case lists:keyfind(Bid, 1, BossHp) of
                                                    {_, 0, _} ->
                                                        Acc;
                                                    {_, Hp1, HpMax1} ->
                                                        [FO#fight_object{hp = Hp1, hp_max = HpMax1} | Acc];
                                                    _ ->
                                                        [FO | Acc]
                                                end
                                                  end,
                                            DefendList = case lists:foldl(Fun, [], DefendListT) of
                                                             DefendListT0 = [_ | _] -> DefendListT0;
                                                             _ ->
                                                                 Fun2 = fun(FO = #fight_object{object_bid = Bid}, Acc) ->
                                                                     case lists:keyfind(Bid, 1, BossHp) of
                                                                         {_, 0, HpMax1} ->
                                                                             [FO#fight_object{hp = HpMax1, hp_max = HpMax1} | Acc];
                                                                         {_, Hp1, HpMax1} ->
                                                                             [FO#fight_object{hp = Hp1, hp_max = HpMax1} | Acc];
                                                                         _ ->
                                                                             [FO | Acc]
                                                                     end
                                                                       end,
                                                                 lists:foldl(Fun2, [], DefendListT)
                                                         end,
                                            CombatMap = unit_data:get_combat_map(UnitId),
                                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{BossId, Reward}]},
                                                ext_args => [{save_replay, false}, {is_show_panel, false}],
                                                formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}],
                                                target_role_name => TarName,combat_map => CombatMap},
                                            case combat_lib:start_combat(NRole, ?COMBAT_TYPE_HOLIDAY_TERM_BEGINS_BOSS, AtkGroup, [DefendList], Args) of
                                                {false, Reason} ->
                                                    {false, Reason};
                                                {ok, _ComPid} ->
                                                    log:save(join, {NRole, ?LS("功能玩法"), ?LS("开学季BOSS")}),
                                                    log:log_gain(Loss, Role, NRole, ?LS("开学季BOSS"), ?LS("挑战开学季BOSS")),
                                                    holiday:push_bid_can_reward(NRole, ?hd_97008_func_term_begins),
                                                    NewRole = role_trigger:fire([#evt_term_beigns_boss{}], NRole),
                                                    {ok, NewRole}
                                            end;
                                        _ ->
                                            {false, ?T("怪物配置有问题")}
                                    end;
                                _ ->
                                    {false, ?T("怪物不存在")}
                            end;
                        _ ->
                            {false, ?T("怪物不存在")}
                    end
            end;
        _ ->
            {false, ?T("挑战已关闭")}
    end.

combat_over(Role = #role{pid = RolePid, m_holiday_term_begins = MHolidayTermBegins = #m_holiday_term_begins{all_boss_dps = AllBossDps}},
        #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList,  hurt_statistics = HurtStatistics, b_stat_info = StatInfo}, #combat{target_role_name = TargetName}, {BossId, Reward}) ->

    BossDpsList = [{Bid, BeHurt}|| #{object_bid := Bid, be_hurt := BeHurt} <- StatInfo],
    ?DEBUG("对开学BOSS的总伤害：~w, 列表:~w", [Dps, BossDpsList]),
    BestPartnerId = case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                        [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                        _ -> 0
                    end,
    Role1 = Role#role{m_holiday_term_begins = MHolidayTermBegins#m_holiday_term_begins{all_boss_dps = AllBossDps + Dps, boss_dps = Dps, boss_dps_list = BossDpsList, hurt_statistics = HurtStatistics, best_partner_id = BestPartnerId}},

    GL = format:val_to_gain(Reward, boss_fight),
    Role2 = case role_gain:do(Role1, GL) of
                {false, _} ->
                    Role1;
                {ok, RoleTemp} ->
                    RoleTemp
            end,
    log:log_gain(GL, Role, Role2, ?LS("开学季BOSS"), util:fbin("伤害:~w, 总伤害:~w", [Dps, AllBossDps + Dps])),
    RoleRank = to_holiday_term_begins_rank_role(Role2),
    case Dps > 0 of
        true ->
            holiday_term_begins_boss:send_info(holiday_term_begins_mgr, info, [{add_dps, Dps, BossDpsList, RolePid}]),
            holiday_term_begins_boss:send_info(holiday_term_begins_mgr, info, [{update_rank, RoleRank}]);
        _ ->
            skip
    end,
    
    holiday:push_bid_can_reward(Role2, ?hd_97008_func_term_begins),
    holiday_term_begins:push_base(Role2),
    sys_conn:pack_send(26708, {BossId, ?COMBAT_RESULT_WIN, Dps, BestPartnerId, Reward, TargetName, HurtStatistics}),
    {ok, Role2}.

to_holiday_term_begins_rank_role(#role{id = Id, face_id = FaceId, lev = Lev, name = Name, power = Power, guild_bag = #guild_bag{name = GName}, m_holiday_term_begins = #m_holiday_term_begins{all_boss_dps = BossDps}, m_avatar = #m_avatar{used = AvatarBaseId}}) ->
    #holiday_term_begins_boss_rank_role{r_id = Id, name = Name, avatar_bid = AvatarBaseId, lev = Lev, face_id = FaceId, power = Power, family_name = GName, all_dps = BossDps, time = date:unixtime()}.

%% 自动扫荡
-spec auto_combat(#role{}) -> {ok, #role{}} | {false, bitstring()}.
auto_combat(Role = #role{pid = RolePid, m_holiday_term_begins = MHolidayTermBegins = #m_holiday_term_begins{order_endtime = OrderEndTime, boss_endtime = BossEndTime, boss_dps = BossDps, boss_dps_list = BossDpsList, all_boss_dps = AllBossDps, best_partner_id = BestPartnerId, hurt_statistics = HurtStatistics}}) ->
    Now = date:unixtime(),
    case Now >= BossEndTime orelse Now < OrderEndTime of
        true ->
            {false, ?T("挑战已关闭")};
        _ ->
            case BossDps =< 0 of
                true ->
                    {false, ?T("先挑战一次才能扫荡")};
                _ ->
                    Loss = format:val_to_loss([{holiday_term_begins_data:get_const(ticket_item_id),1}], boss_fight),
                    case role_gain:do(Role, Loss) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            case holiday_term_begins_mgr:get_boss(0) of
                                #holiday_term_begins_boss{boss_id = BossId, unit_id = UnitId, reward = Reward} ->
                                    #unit_data{name = TarName} = unit_data:get(UnitId),
                                    Role2 = Role1#role{m_holiday_term_begins = MHolidayTermBegins#m_holiday_term_begins{all_boss_dps = AllBossDps + BossDps}},
                                    Gain = format:val_to_gain(Reward, boss_fight),
                                    NRole = case role_gain:do(Role2, Gain) of
                                                {false, _} ->
                                                    Role2;
                                                {ok, RoleTemp} ->
                                                    RoleTemp
                                            end,
                                    log:log_gain(Loss ++ Gain, Role, NRole, ?LS("开学季BOSS"), util:fbin("扫荡伤害:~w, 总伤害：~w", [BossDps, AllBossDps + BossDps])),
                                    RoleRank = to_holiday_term_begins_rank_role(NRole),
                                    holiday_term_begins_boss:send_info(holiday_term_begins_mgr, info, [{add_dps, BossDps, BossDpsList, RolePid}]),
                                    holiday_term_begins_boss:send_info(holiday_term_begins_mgr, info, [{update_rank, RoleRank}]),
                                    holiday:push_bid_can_reward(NRole, ?hd_97008_func_term_begins),
                                    holiday_term_begins:push_base(Role2),
                                    sys_conn:pack_send(26708, {BossId, ?COMBAT_RESULT_WIN, BossDps, BestPartnerId, Reward, TarName, HurtStatistics}),
                                    {ok, NRole};
                                _ ->
                                    {false, ?T("怪物不存在")}
                            end
                    end
            end
    end.

%% 购买准考证
buy(_Role, Num) when Num =< 0 ->
    {false, ?T("购买次数小于0")};
buy(Role = #role{m_holiday_term_begins = #m_holiday_term_begins{boss_endtime = BossEndTime}}, Num) ->
    Now = date:unixtime(),
    case Now < BossEndTime of
        true ->
            Cfg0 = [holiday_term_begins_data:get_const(entrance_exam_cost)],
            Cfg = [{ItemId, NumT * Num} || {ItemId, NumT} <- Cfg0],
            Loss = format:val_to_loss(Cfg, term_begins_buy),
            Gain = format:val_to_gain([{holiday_term_begins_data:get_const(ticket_item_id), Num}], term_begins_buy),
            GL = Loss ++ Gain,
            case role_gain:do(Role, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    holiday:push_bid_can_reward(NRole, ?hd_97008_func_term_begins),
                    log:log_gain(GL, Role, NRole, ?LS("开学季BOSS"), util:fbin("购买准考证 ~w", [Num])),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.

%% @doc 根据排名获取角色ID
-spec rank_roleid(pos_integer()) -> role_id() | null.
rank_roleid(Rank) ->
    case ets:lookup(term_begins_rank, Rank) of
        [#holiday_term_begins_boss_rank{id = RoleId}] -> RoleId;
        _ -> null
    end.

%% @doc 根据排名获取角色信息
-spec rank_role(pos_integer()) -> {ok, #holiday_term_begins_boss_rank_role{}} | false.
rank_role(Rank) ->
    case rank_roleid(Rank) of
        null -> false;
        RoleId -> get_role(RoleId)
    end.

%% @doc 获取指定玩家信息
-spec get_role(role_id()) -> {ok, #holiday_term_begins_boss_rank_role{}} | false.
get_role(RoleId) ->
    case ets:lookup(term_begins_role, RoleId) of
        [R] -> {ok, R};
        _ -> false
    end.

%% @doc 跨服获取指定玩家信息
-spec cluster_get_role(role_id()) -> {ok, #holiday_term_begins_boss_rank_role{}} | false.
cluster_get_role(RoleId) ->
    case send_call(?MODULE, get_role, [RoleId]) of
        {false, Msg} ->
            ?ERR("开学BOSS获取~w排行数据出错[~ts]", [RoleId, Msg]),
            false;
        {ok, R} ->
            {ok, R};
        _ ->
            false
    end.

%% 角色获取排名
roleid_rank(RoleId) ->
    case get_role(RoleId) of
        {ok, #holiday_term_begins_boss_rank_role{rank = Rank}} -> Rank;
        _ -> 0
    end.

%% 获取角色排行
roleid_rank_per(RoleId) ->
    MaxRank = max(100, max_rank()),
    Rank = roleid_rank(RoleId),
    util:uceil(Rank * 100 / MaxRank).

%% @doc 跨服获取角色排行伤害信息
-spec cluster_roleid_rank_per(role_id()) -> pos_integer().
cluster_roleid_rank_per(RoleId) ->
    case send_call(?MODULE, roleid_rank_per, [RoleId]) of
        {false, Msg} ->
            ?ERR("开学BOSS获取~w排行数据比例出错[~ts]", [RoleId, Msg]),
            0;
        RankPer when is_integer(RankPer) ->
            RankPer;
        _ ->
            0
    end.

%% 获取角色排行伤害
rank_dps(Rank) ->
    case ets:lookup(term_begins_rank, Rank) of
        [#holiday_term_begins_boss_rank{all_dps = NextAllDps}] -> NextAllDps;
        _ -> 1
    end.

%% @doc 跨服获取角色排行伤害信息
-spec cluster_rank_dps(pos_integer()) -> pos_integer().
cluster_rank_dps(Rank) ->
    case send_call(?MODULE, rank_dps, [Rank]) of
        {false, Msg} ->
            ?ERR("开学BOSS获取~w排行数据伤害出错[~ts]", [Rank, Msg]),
            1;
        Dps when is_integer(Dps) ->
            Dps;
        _ ->
            1
    end.

%% @doc 跨服获取指定玩家信息
-spec cluster_list_rank(Num::pos_integer()) -> [#holiday_term_begins_boss_rank_role{}].
cluster_list_rank(Num) ->
    case send_call(?MODULE, list_rank, [Num]) of
        {false, Msg} ->
            ?ERR("开学BOSS获取最大排行榜出错[~ts]", [Msg]),
            [];
        List when is_list(List) ->
            List;
        _ ->
            []
    end.

%% @doc 获取指定排行榜信息
-spec list_rank(Num::pos_integer()) -> [#holiday_term_begins_boss_rank_role{}].
list_rank(Num) when Num > 0 ->
    list_rank(1, Num);
list_rank(_Num) ->
    list_rank(1, 100).

%% @doc 获取指定排行榜信息
-spec list_rank(StartRank::pos_integer(), EndRank::pos_integer()) -> [#holiday_term_begins_boss_rank_role{}].
list_rank(StartRank, EndRank) ->
    do_list_rank(StartRank, EndRank, []).
do_list_rank(StartRank, EndRank, L) when StartRank > EndRank ->
    lists:reverse(L);
do_list_rank(StartRank, EndRank, L) ->
    case rank_role(StartRank) of
        {ok, R} -> do_list_rank(StartRank + 1, EndRank, [R | L]);
        _ -> lists:reverse(L)
    end.

%% @doc 最后排行名次
-spec max_rank() -> non_neg_integer().
max_rank() -> ets:info(term_begins_rank, size).

%% @doc 跨服获取最后排行名次
-spec cluster_max_rank() -> non_neg_integer().
cluster_max_rank() ->
    case send_call(?MODULE, max_rank, []) of
        {false, Msg} ->
            ?ERR("开学BOSS获取最大层数出错[~ts]", [Msg]),
            0;
        MaxRank when is_integer(MaxRank) ->
            MaxRank;
        _ ->
            0
    end.

%% 根据跨服开启状况，向不同结点发送请求
send_info(M, F, A) ->
    case sys_env:get(term_main_srv) of
        undefined ->
            catch apply(M, F, A);
        #srv{id = MainSrvId} ->
            cluster_lib:cast(MainSrvId, M, F, A);
        _ ->
            false
    end.
send_call(M, F, A) ->
    case sys_env:get(term_main_srv) of
        undefined ->
            catch apply(M, F, A);
        #srv{id = MainSrvId} ->
            cluster_lib:call(MainSrvId, M, F, A);
        _ ->
            false
    end.
