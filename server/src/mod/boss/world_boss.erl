%%----------------------------------------------------
%% 世界BOSS逻辑处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(world_boss).
-export([
    login/1
    ,gm/2
    ,push/1
    ,push_boss/1
    ,apply_num/1
    ,buy_num/1
    ,ref_boss/2
    ,can_skip_combat/1
    ,combat/2
    ,combat_stop/2
    ,combat_over/4
    ,apply_sync_hurt/2
]).
-include("common.hrl").
-include("role.hrl").
-include("boss.hrl").
-include("log.hrl").
-include("combat.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("vip.hrl").
-include("unit.hrl").
-include("trigger.hrl").

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_boss = #m_boss{world_num_time = 0}}) ->
    {ok, set_num_timer(Role)};
login(Role = #role{m_boss = MBoss = #m_boss{world_num_time = Time, world_can_num = Num}}) ->
    case Num >= boss_data:get_const(limit_time) of 
        true ->
            {ok, Role#role{m_boss = MBoss#m_boss{world_num_time = 0}}};
        _ ->
            Now = date:unixtime(),
            T = Now - Time,
            AddNum = T div boss_data:get_const(renew_time),
            NewTime = Now - T rem boss_data:get_const(renew_time),
            NewNum = min(Num + AddNum, boss_data:get_const(limit_time)),
            NRole = Role#role{m_boss = MBoss#m_boss{world_num_time = NewTime, world_can_num = NewNum}},
            {ok, set_num_timer(NRole)} 
    end.

%% @doc GM命令设置
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role, {ref_boss, BossId}) ->
    world_boss_mgr:info({ref_boss, BossId}),
    {ok, Role};
gm(Role = #role{id = RoleId, name = Name, sex = Sex, face_id = Face, lev = Lev}, {boss_hurt, BossId, Hurt0}) ->
    Hurt = max(0, min(ets:lookup_element(world_boss, BossId, #world_boss.hp), Hurt0)),
    case Hurt > 0 of
        true ->
            NowHp = ets:update_counter(world_boss, BossId, {#world_boss.hp, -Hurt}),
            R = #world_boss_role{id = RoleId, name = Name, sex = Sex, face = Face, lev = Lev, hurt = Hurt, time = date:unixtime()},
            case NowHp > 0 of
                true -> skip;
                _ -> world_boss_mgr:boss_die(BossId) 
            end,
            world_boss_mgr:sync_hurt(BossId, R),
            {ok, Role};
        _ ->
            {ok, Role}
    end.

%% @doc 个人信息推送
-spec push(#role{}) -> ok.
push(#role{m_boss = #m_boss{world_can_num = CanNum, world_buy_num = BuyNum, world_num_time = Time0}}) ->
    Time = util:if_true(Time0 =:= 0, 0, Time0 + boss_data:get_const(renew_time)),
    sys_conn:pack_send(20530, {CanNum, BuyNum, Time}),
    ok.

%% @doc 推送世界BOSS信息
-spec push_boss(#role{}) -> ok.
push_boss(Role = #role{}) ->
    L = world_boss_mgr:list_boss(),
    CliL = [{BossId, RNum, max(Hp,0), HpMax, RefTime} || #world_boss{id = BossId, rnum = RNum, hp = Hp, hp_max = HpMax, ref_time = RefTime} <- L, check_boss_show(BossId, Role)],
    sys_conn:pack_send(20535, {CliL}),
    ok.
check_boss_show(BossId, #role{lev = Lev}) ->
    #world_boss_data{show_lev = NeedLev} = boss_data:get_world_boss(BossId),
    Lev >= NeedLev.

%% @doc 设置累计次数时间
set_num_timer(Role = #role{m_boss = MBoss = #m_boss{world_num_time = Time, world_can_num = Num}}) ->
    case Num >= boss_data:get_const(limit_time) of 
        true -> 
            role_timer:del(world_boss_num_timer, Role#role{m_boss = MBoss#m_boss{world_num_time = 0}});
        _ when Time =:= 0 -> 
            Role1 = Role#role{m_boss = MBoss#m_boss{world_num_time = date:unixtime()}},
            role_timer:set(#timer{id = world_boss_num_timer, m = ?MODULE, f = apply_num, timeout = boss_data:get_const(renew_time)*1000}, Role1);
        _ ->
            role_timer:set(#timer{id = world_boss_num_timer, m = ?MODULE, f = apply_num, timeout = max(1,boss_data:get_const(renew_time)+Time-date:unixtime()) * 1000}, Role)
    end.

%% @doc 定时增加挑战次数
-spec apply_num(#role{}) -> {ok, #role{}}.
apply_num(Role = #role{m_boss = MBoss = #m_boss{world_can_num = Num}}) ->
    NRole = 
    case Num >= boss_data:get_const(limit_time) of 
        true ->
            Role#role{m_boss = MBoss#m_boss{world_num_time = 0}};
        _ ->
            set_num_timer(Role#role{m_boss = MBoss#m_boss{world_num_time = 0, world_can_num = Num + 1}})
    end,
    push(NRole),
    {ok, NRole}.

%% @doc 购买次数
-spec buy_num(#role{}) -> {ok, #role{}} | {false, binary()}.
buy_num(Role = #role{m_boss = MBoss = #m_boss{world_can_num = Num, world_buy_num = BuyNum}, m_vip = #m_vip{lev = VipLev}}) ->
    case boss_data:world_buy_num(BuyNum + 1) of 
        #{vip := NeedVip} when NeedVip > VipLev ->
            {false, util:fbin(?T("需要VIP~w才能购买"), [NeedVip])};
        #{cost := Cost} ->
            GL = [#loss{label = gold, val = Cost}],
            case role_gain:do_notice(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    NRole = set_num_timer(Role1#role{m_boss = MBoss#m_boss{world_can_num = Num + 1, world_buy_num = BuyNum + 1}}),
                    log:log_gain(GL, Role, NRole, ?log_world_boss, util:fbin("购买次数num:~w", [BuyNum])),
                    push(NRole),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("今天购买次数已用完")}
    end.

%% @doc 刷新BOSS
-spec ref_boss(#role{}, BossId::pos_integer()) -> {ok, #role{}} | {false, binary()}.
ref_boss(Role, BossId) ->
    case boss_data:get_world_boss(BossId) of 
        #world_boss_data{ref_item_num = ItemNum} ->
            NeedItemBid = boss_data:get_const(boss_item),
            GL = format:val_to_loss([{NeedItemBid, ItemNum}], ref_boss),
            case role_gain:do(Role, GL) of 
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    case world_boss_mgr:ref_boss(BossId) of 
                        ok ->
                            log:log_gain(GL, Role, NRole, ?log_world_boss, util:fbin("刷新BOSS:~w", [BossId])),
                            {ok, NRole};
                        {false, Reason} ->
                            {false, Reason}
                    end
            end;
        _ ->
            {false, ?T("配置数据不存在")}
    end.

%% @doc 是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{lev = Lev, m_vip = #m_vip{lev = VipLev}}) ->
    case VipLev >= boss_data:get_const(vip_lev) orelse Lev >= boss_data:get_const(skip_lev) of
        true -> true;
        _ -> {false, util:fbin(?T("需要vip~w或玩家~w级才可跳过"), [boss_data:get_const(vip_lev), boss_data:get_const(skip_lev)])}
    end.

%% @doc 挑战世界BOSS
-spec combat(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(#role{m_boss = #m_boss{world_can_num = 0}}, _BossId) ->
    {false, ?T("挑战次数不足")};
combat(Role = #role{lev = Lev}, BossId) ->
    case boss_data:get_world_boss(BossId) of 
        #world_boss_data{lev = NeedLev} when NeedLev > Lev ->
            {false, ?T("等级不足")};
        #world_boss_data{name = BossName} ->
            case world_boss_mgr:get_boss(BossId) of 
                {ok, #world_boss{hp = Hp}} when Hp > 0 ->
                    {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(Role),
                    dungeon:push_buff(Role),
                    DunAttrs = dungeon:buff_attr(Role),
                    AttackList0 = combat_lib:gen_fight_objects(Role, FightPos),
                    AttackList1 = [combat_lib:add_base_attr(FO, DunAttrs) || FO <- AttackList0],
                    AttackList = sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ AttackList1,
                    [DefList] = unit_monster:gen_fight_objects(Lev, BossId),
                    case lists:keyfind(true, #fight_object.is_boss, DefList) of 
                        false ->
                            {false, ?T("Boss单位不存在")};
                        BossFO ->
                            NewDefList = lists:keyreplace(true, #fight_object.is_boss, DefList, BossFO#fight_object{hp = Hp}),
                            #unit_data{formation = {BFormationType, BFormationLev}} = unit_data:get(BossId),
                            Args = #{on_role_combat_end => {?MODULE, combat_over, [{BossId}]}, ext_args => [{cli_ext_args, [BossId]}], formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], target_role_name => BossName},
                            case combat_lib:start_combat(Role, ?COMBAT_TYPE_WORLD_BOSS, AttackList, [NewDefList], Args) of
                                {false, Reason} -> 
                                    {false, Reason};
                                {ok, _ComPid} ->
                                    put(world_boss_id, BossId),
                                    put(world_boss_hurt, 0),
                                    {ok, Role}
                            end 
                    end;
                _ ->
                    {false, ?T("Boss已死亡")}
            end;
        _ ->
            {false, ?T("查找不到Boss配置数据")}
    end.

%% @doc 战斗中止处理
-spec combat_stop(#role{}, pos_integer()) -> ok.
combat_stop(#role{combat_type_list = TypeList}, BossId) ->
    ComBossId = get(world_boss_id),
    case lists:keyfind(?COMBAT_TYPE_WORLD_BOSS, 1, TypeList) of 
        {_, CombatPid} when ComBossId =:= BossId ->
            combat:stop(CombatPid, lose),
            ok;
        _ -> ok 
    end.

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{m_boss = MBoss = #m_boss{world_can_num = CanNum, world_had_num = HadNum}}, #combat_result{}, _Combat, {BossId}) ->
    Hurt = get(world_boss_hurt),
    case Hurt > 0 of 
        true ->
            {ok, #world_boss{hp_max = HpMax}} = world_boss_mgr:get_boss(BossId),
            HurtPer = round(Hurt * 100 / HpMax),
            D = boss_data:world_combat_reward({BossId, HurtPer}),
            PerItems = maps:get(per_items, D, []),
            PerItems1 = [{Bid,round(Num*Hurt/HpMax)} || {Bid, Num} <- PerItems],
            DropIds = maps:get(drop_ids, D, []),
            ?DEBUG("角色[~ts]打世界BOSS[~w] 伤害值为:~w per_hurt:~w per_items:~w", [Role#role.name, BossId, Hurt, HurtPer, PerItems1]),
            #world_boss_data{base_items = BaseItems, name = BossName} = boss_data:get_world_boss(BossId),
            {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropIds),
            AllItems0 = item_lib:merge(PerItems1, BaseItems),
            AllItems = item_lib:merge(DropItems, AllItems0),

            Role1 = Role#role{m_boss = MBoss#m_boss{world_can_num = max(0, CanNum - 1), world_had_num = HadNum + 1}},
            GL = format:val_to_gain(AllItems, world_boss),
            {ok, Role2, _GainOpt} = role_gain:do_mail(Role1, GL, ?T("世界Boss挑战奖励补发"), color:msg(?T("尊敬的玩家，您在历练殿挑战~ts时装备背包已满。请收下本次挑战奖励"), [{green, BossName}]), ?mail_remark_world_boss),
            log:log_gain(GL, Role, Role2, ?log_world_boss, util:fbin("挑战世界BOSS:~w", [BossId])),

            %% {ok, Role2, RewardItems} = drop_lib:gain_combat_drop(Role1, Combat, ?COMBAT_RESULT_WIN, AllItems, ?log_world_boss, util:fbin("挑战世界BOSS=~w", [BossId])),
            NRole = set_num_timer(Role2),
            push(NRole),
            log:save(join, {NRole, ?LS("世界BOSS"), BossName}),
            sys_conn:pack_send(20539, {BossId, Hurt, combat_end:gen_cli_items(AllItems, [])}),
            drop_lib:drop_notice(NoticeMsg),
            NewRole = role_trigger:fire(#evt_world_boss_fight{}, NRole),
            {ok, NewRole, #{is_show_panel => ?false}};
        _ ->
            ?INFO("角色[~ts]打世界BOSS[~w] 伤害值为:~w", [Role#role.name, BossId, Hurt]),
            notice:alert(?T("本次挑战Boss累计伤害值为0，不消耗次数")),
            {ok, Role, #{is_show_panel => ?false}}
    end.

%% @doc 气血同步处理
-spec apply_sync_hurt(#role{}, tuple()) -> ok | {ok, #role{}}.
apply_sync_hurt(Role = #role{id = RoleId, name = Name, sex = Sex, face_id = Face, lev = Lev, power = Power}, {CombatPid, Hurt}) when Hurt > 0 ->
    BossId = get(world_boss_id),
    NowHp = ets:update_counter(world_boss, BossId, {#world_boss.hp, -Hurt}),
    RealHurt = 
    case NowHp > 0 of 
        true ->
            Hurt;
        _ -> %% BOSS死了
            combat:stop(CombatPid, lose),
            role_group:apply(world, {?MODULE, combat_stop, [BossId]}),
            Hurt - abs(NowHp)
    end,
    NewRole =
    case RealHurt > 0 andalso NowHp =< 0 of
        true ->
            world_boss_mgr:boss_die(BossId),
            role_trigger:fire(#evt_world_boss_fight_ko{}, Role);
        _ ->
            Role
    end,
    case RealHurt > 0 of
        true ->
            R = #world_boss_role{id = RoleId, name = Name, sex = Sex, face = Face, lev = Lev, hurt = RealHurt, time = date:unixtime(), power = Power},
            put(world_boss_hurt, get(world_boss_hurt) + RealHurt),
            world_boss_mgr:sync_hurt(BossId, R),
            ok;
        _ ->
            ok
    end,
    {ok, NewRole};
apply_sync_hurt(_Role, _Hurt) ->
    ok.
