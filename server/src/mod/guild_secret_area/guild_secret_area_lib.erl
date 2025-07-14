%%----------------------------------------------------
%% 公会秘境
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_secret_area_lib).
-export([
    push/2
    ,push/3
    ,crusade/2
    ,loss_vitality/2
    ,combat_start/5
    ,ban_boss/1
    ,start_crusade/5
    ,login/1
    ,combat_over/4
    ,buy_time/2
    ,get_progress_reward/2
    ,mop/2
%%    ,zero_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("guild_secret_area.hrl").
-include("guild.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("avatar.hrl").
-include("trigger.hrl").
-include("face.hrl").

%% @doc 0点刷新挑战次数和购买次数（废弃）
%%-spec zero_flush(#role{}) -> {ok, #role{}}.
%%zero_flush(Role = #role{}) ->
%%    {RoleGid, RoleNumber, _PlayTime, _BuyTime, Dps} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0}),
%%    NewRole = var:set_var(Role, other, ?var_other_guild_secret_time, {RoleGid, RoleNumber, 0, 0, Dps}),
%%    {ok, NewRole}.

%% @doc 登录时处理更新boss挑战次数
login(Role = #role{guild_bag = #guild_bag{id = Gid, pid = Pid}}) ->
    #guild_secret_area{number = Number, boss_detail = #boss_detail{bid = BossId}, last_crusade = NowCrusade} = guild_secret_area_mgr:get_guild_secret(Gid),
    {RoleGid, RoleNumber, PlayTime, BuyTime, _Dps, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
    Now = date:unixtime(),
    LastSecond = date:diff(second, Now, LastUpdateTime),
    NeedSecond = ?player_reset_interval,
    NewRole =
        case is_pid(Pid) andalso BossId > 0 of
            true when BanGid =:= Gid andalso BanNumber =:= Number ->
                Role;
            true when RoleGid =:= Gid andalso RoleNumber =:= Number ->
                Role;
            true when LastSecond < NeedSecond ->
                Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {Gid, Number, PlayTime, BuyTime, 0, LastUpdateTime}),
                Role1;
            true ->
                Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {Gid, Number, 0, 0, 0, NowCrusade}),
                Role1;
            _ ->
                Role
        end,
    {ok, NewRole}.

%% @doc 购买挑战次数
-spec buy_time(#role{}, pos_integer()) -> {ok, #role{}} | {false, string()}.
buy_time(Role = #role{guild_bag = #guild_bag{id = Gid, pid = Pid, lev = GuildLev}}, BossId) ->
    #guild_secret_area{number = Number, boss_detail = #boss_detail{bid = OldBossId, count_time = CountTime}} = guild_secret_area_mgr:get_guild_secret(Gid),
    {RoleGid, RoleNumber, PlayTime, BuyTime, Dps, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
    OldResidueTime = get_residue_time_information(Role),
    {OldResidueBuyTime, _OldBuyLoss} = get_residue_buy_time_information(Role),
    GuildLevLimit = ?guild_secret_open_lev,
    case is_pid(Pid) of
        true when GuildLev < GuildLevLimit ->
            {false, ?T("公会等级不够")};
        true when BanGid =:= Gid andalso BanNumber =:= Number ->
            {false, ?T("不能挑战此Boss"), OldResidueTime, OldResidueBuyTime};
        true when CountTime > 0 ->
            {false, ?T("Boss已结算，无需购买"), OldResidueTime, OldResidueBuyTime};
        true ->
            case RoleGid =:= Gid andalso RoleNumber =:= Number andalso BossId =:= OldBossId of
                true ->
                    case guild_secret_area_data:get_buy_time(BuyTime + 1) of
                        LossList when is_list(LossList) ->
                            Loss = format:val_to_loss(LossList, guild_secret_area),
                            case role_gain:do(Role, Loss) of
                                {ok, LossRole} ->
                                    NewRole = var:set_var(LossRole, other, ?var_other_guild_secret_time, {RoleGid, RoleNumber, PlayTime, BuyTime + 1, Dps, LastUpdateTime}),
                                    ResidueTime = get_residue_time_information(NewRole),
                                    {ResidueBuyTime, _BuyLoss} = get_residue_buy_time_information(NewRole),
                                    log:log_gain(Loss, Role, LossRole, ?LS("公会秘境"), ?LS("公会秘境购买次数")),
                                    {ok, NewRole, ResidueTime, ResidueBuyTime};
                                _ ->
                                    {false, ?T("资产不足"), OldResidueTime, OldResidueBuyTime}
                            end;
                        _ ->
                            {false, ?T("购买次数已满"), OldResidueTime, OldResidueBuyTime}
                    end;
                _ ->
                    {false, ?T("该boss还未开启哦~"), OldResidueTime, OldResidueBuyTime}
            end;
        _ ->
            {false, ?T("你没有公会"), OldResidueTime, OldResidueBuyTime}
    end.

%% @doc 讨伐boss
-spec crusade(pos_integer(), #role{}) -> ok | {false, string()}.
crusade(BossId, Role) ->
    %%检查条件 资产扣除 执行讨伐
    crusade([check_cond, do_crusade], BossId, Role, #{}).

%% @doc 推送协议
-spec push(pos_integer(), #role{}) -> ok.
push(26800, Role = #role{guild_bag = #guild_bag{id = GId, pid = Pid}}) ->
    GuildSecret = #guild_secret_area{number = Number, boss_detail = #boss_detail{bid = OldBossId, count_time = CountTime}, last_crusade = LastCrusade} = guild_secret_area_mgr:get_guild_secret(GId),
    %%获得剩余次数
    ResidueTime = get_residue_time_information(Role),
    %%获得剩余购买次数和下一次购买资产
    {ResidueBuyTime, BuyLoss} = get_residue_buy_time_information(Role),
    %%获得阶段奖励情况
    {RoleGid, RoleNumber, RewardList} = var:get_var(Role, other, ?var_other_guild_secret_progress_reward, {{0, <<>>}, 0, []}),
    NewRewardList =
        case RoleGid =:= GId andalso RoleNumber =:= Number andalso is_pid(Pid) of
            true ->
                RewardList;
            _ ->
                []
        end,
    IsReward =
        case check_progress_reward(Role) of
                   ok ->
                       ?true;
                   _ ->
                       ?false
               end,
    %%获得挑战情况
    {ModGid, ModNumber, _PlayTime, _BuyTime, Dps, _LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    NewDps =
        case ModGid =:= GId andalso ModNumber =:= Number andalso is_pid(Pid) of
            true ->
                Dps;
            _ ->
                0
        end,
    Now = date:unixtime(),
    LastSecond = date:diff(second, Now, LastCrusade),
    NeedSecond = ?player_reset_interval,
    IsSameDay = date:is_same_day(CountTime, Now),
    Button =
    case OldBossId > 0 of
        true when CountTime =:= 0 ->
            ?false;
        true when IsSameDay =:= true ->
            ?false;
        true when LastSecond < NeedSecond ->
            ?false;
        _ ->
            ?true
    end,
    role:pack_send(26800, {ResidueTime, ResidueBuyTime, BuyLoss, GuildSecret, NewRewardList, NewDps, Button, IsReward}),
    ok;
push(26810, #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{vitality = Vitality}} ->
            role:pack_send(26810, {Vitality}),
            ok;
        _ ->
            ok
    end;
push(_, _) ->
    ok.

%% @doc 推送协议
-spec push(pos_integer(), #role{}, tuple()) -> ok.
push(26807, #role{}, Data) ->
    role:pack_send(26807, Data),
    ok;
push(26808, #role{}, {Flag, UseTime, PutItemList, RewardList}) ->
    role:pack_send(26808, {Flag, UseTime, PutItemList, RewardList}),
    ok;
push(26809, #role{}, Data) ->
    role:pack_send(26809, Data),
    ok;
push(_, _, _) ->
    ok.


%% @doc 扣除公会活跃值
-spec loss_vitality(#guild{}, pos_integer()) -> {sync, ok, #guild{}} | {ok, {false, string()}}.
loss_vitality(Guild = #guild{vitality = Vitality}, LossNum) ->
    case Vitality >= LossNum of
        true ->
            NewGuild = Guild#guild{vitality = Vitality - LossNum},
            {sync, ok, NewGuild};
        _ ->
            {ok, {false, ?T("公会活跃度不足")}}
    end.

%% @doc 挑战公会秘境Boss
-spec combat_start(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, string()}.
combat_start(Role = #role{lev = Lev}, BossId, FormationType, PosInfo, HallowsId) ->
    case check_can_combat([count, formation, boss, unit], Role, #{boss_id => BossId, formation => FormationType, pos_info => PosInfo, hallows_id => HallowsId}) of
        {false, Msg} -> {false, Msg};
        {Hp, _UnitId} ->
            CombatType = ?COMBAT_TYPE_GUILD_SECRET_AREA_BOSS,
            FormationLev = formation_lib:get_formation_lev(Role, FormationType),
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
            AtkGroup0 = combat_lib:gen_fight_objects(Role, FightPos),
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ AtkGroup0,
            #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} = unit_data:get(BossId),
            {RoleGid, RoleNumber, PlayTime, BuyTime, _Dps, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
            Args = #{
                on_role_combat_end => {?MODULE, combat_over, [{RoleGid, RoleNumber, PlayTime, BuyTime, BossId, LastUpdateTime}]}
                ,ext_args => [{cli_ext_args, [BossId]}, {is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                ,target_role_name => TarName
            },
            case unit_monster:gen_fight_objects(Lev, BossId) of
                [] -> {false, ?T("怪物配置有问题")};
                [DefendList | _] ->
                    NewDefendList = get_new_hp(DefendList, Hp, []),
                    case combat_lib:start_combat(Role, CombatType, AtkGroup, [NewDefendList], Args) of
                        {ok, _CombatPid} ->
                            log:save(join, {Role, ?LS("功能玩法"), ?LS("公会秘境")}),
                            case formation:set_sys_formation(Role, ?FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS, FormationType, PosInfo, HallowsId) of
                                {ok, NewRole} ->
                                    NewRole11 = role_trigger:fire([#evt_guild_secret_area_combat{}], NewRole),
                                    {ok, CombatType, NewRole11};
                                _ ->
                                    {ok, CombatType, Role}
                            end;
                        {false, Msg} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法挑战公会秘境Boss")}
                    end
            end
    end.

%% @doc 挑战公会秘境Boss
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{id = RId, name = Name, lev = Lev, power = Power, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}},
    #combat_result{total_hurt = Dps, hurt_statistics = HurtStatistics}, #combat{},
    {RoleGid, RoleNumber, PlayTime, BuyTime, BossId, LastUpdateTime}) ->
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    NewRole =
    case guild_secret_area_mgr:call({kill_boss, RoleGid, RoleNumber, Dps, RId, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}) of
        ok ->
            Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {RoleGid, RoleNumber, PlayTime + 1, BuyTime, Dps, LastUpdateTime}),
            Role2 = reward_combat_over(Role1, Dps, BossId, HurtStatistics),
            Role2;
        {false, Reason} ->
            notice:alert(Reason),
            Role;
        _ ->
            Role
    end,
    push(26800, NewRole),
    {ok, NewRole}.

%% @doc 刚入会禁止参加挑战Boss
-spec ban_boss(#role{}) -> #role{}.
ban_boss(Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    #guild_secret_area{number = Number, boss_detail = #boss_detail{bid = BossId}} = guild_secret_area_mgr:get_guild_secret(Gid),
    case BossId > 0 of
        true ->
            NewRole = var:set_var(Role, other, ?var_other_guild_secret_ban, {Gid, Number}),
            NewRole;
        _ ->
            Role
    end.

%% @doc 开始讨伐时给每个公会成员刷新挑战次数
-spec start_crusade(#role{}, pos_integer(), pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | ok.
start_crusade(Role = #role{guild_bag = #guild_bag{id = Gid}}, Gid, Number, EndTime, NowUpdateTime) ->
    {_, _, LastPlayTime, LastBuyTime, _, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    Now = date:unixtime(),
    LastSecond = date:diff(second, Now, LastUpdateTime),
    NeedSecond = ?player_reset_interval,
    Role2 =
        case LastSecond < NeedSecond of
            true ->
                Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {Gid, Number, LastPlayTime, LastBuyTime, 0, LastUpdateTime}),
                Role1;
            _ ->
                Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {Gid, Number, 0, 0, 0, NowUpdateTime}),
                Role1
        end,
    Role3 = var:set_var(Role2, other, ?var_other_guild_secret_push, {Gid, Number, ?true}),
    push(26807, Role3, {?false, EndTime}),
    push(26800, Role3),
    push(26810, Role3),
    {ok, Role3};
start_crusade(_, _, _, _, _) ->
    ok.

%% @doc 领取阶段奖励
-spec get_progress_reward(tuple(), #role{}) -> {ok, #role{}} | {false, string()}.
get_progress_reward({BossId, Order}, Role) ->
  get_progress_reward([guild, check_cond, reward], Role, #{boss_id => BossId, order => Order}).

%% @doc 扫荡boss
-spec mop(pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
mop(BossId, Role = #role{id = RId, name = Name, lev = Lev, power = Power, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}}) ->
    case check_can_combat([count, boss, unit], Role, #{boss_id => BossId}) of
        {false, Msg} -> {false, Msg};
        {_Hp, _UnitId} ->
            {RoleGid, RoleNumber, PlayTime, BuyTime, Dps, LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
            case Dps > 0 of
                true ->
                    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                    case guild_secret_area_mgr:call({kill_boss, RoleGid, RoleNumber, Dps, RId, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}) of
                        ok ->
                            Role1 = var:set_var(Role, other, ?var_other_guild_secret_time, {RoleGid, RoleNumber, PlayTime + 1, BuyTime, Dps, LastUpdateTime}),
                            Role2 = reward_combat_over(Role1, Dps, BossId),
                            NewRole = role_trigger:fire([#evt_guild_secret_area_combat{}], Role2),
                            {ok, NewRole};
                        {false, _Reason} ->
                            {false, _Reason};
                        _ ->
                            {false, ?T("扫荡失败")}
                    end;
                _ ->
                    {false, ?T("需要挑战过一次才能扫荡喔!")}
            end
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%执行讨伐boss
crusade([], _, _, _) -> ok;
crusade([One | Rest], BossId, Role, Args) ->
    case do_crusade(One, BossId, Role, Args) of
        ok ->
            crusade(Rest, BossId, Role, Args);
        {ok, NewArgs} ->
            crusade(Rest, BossId, Role, NewArgs);
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("讨伐失败")}
    end;
crusade(_, _, _, _) ->
    {false, ?T("讨伐失败")}.

%%判断讨伐条件
do_crusade(check_cond, BossId, #role{guild_bag = #guild_bag{post = Post, lev = GuildLev}}, Args) ->
    case guild_secret_area_data:get_boss(BossId) of
        {NeedLev, LiveTime, LossNum} when GuildLev >= NeedLev ->
            case Post =:= ?guild_post_leader orelse Post =:= ?guild_post_vice_leader of
                true ->
                    {ok, Args#{live_time => LiveTime, loss_num => LossNum}};
                _ ->
                    {false, ?T("需要会长或者副会长消耗公会活跃开启")}
            end;
        {_, _, _} ->
            {false, ?T("公会等级不足")};
        _ ->
            {false, ?T("配置错误")}
    end;
%%执行讨伐
do_crusade(do_crusade, BossId, #role{guild_bag = #guild_bag{id = Gid}}, #{live_time := LiveTime, loss_num := LossNum}) ->
    %%更新讨伐的Boss的信息
    case guild_secret_area_mgr:call({update_guild_secret, Gid, BossId, LiveTime, LossNum}) of
        {ok, Number, EndTime, NowUpdateTime} ->
            case guild_member:mems_apply(Gid, all, {?MODULE, start_crusade, [Gid, Number, EndTime, NowUpdateTime]}) of
                ok ->
                    ok;
                _ ->
                    {false, ?T("你没有公会")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("讨伐失败")}
    end;
 do_crusade(_, _, _, _) ->
    {false, ?T("参数错误")}.

%%获得剩余次数
get_residue_time_information(Role = #role{guild_bag = #guild_bag{id = Gid, pid = Pid}}) ->
    #guild_secret_area{number = Number} = guild_secret_area_mgr:get_guild_secret(Gid),
    {RoleGid, RoleNumber, PlayTime, BuyTime, _Dps, _LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
    case is_pid(Pid) of
        true ->
            case BanGid =:= Gid andalso BanNumber =:= Number of
                true ->
                    0;
                _ ->
                    case RoleGid =:= Gid andalso RoleNumber =:= Number of
                        true ->
                            FreeTime = ?guild_secret_free_time,
                            ResidueTime =  max(0, FreeTime + BuyTime - PlayTime),
                            ResidueTime;
                        _ ->
                            0
                    end
            end;
        _ ->
            0
    end.

%%获得剩余购买次数和下一次购买资产
get_residue_buy_time_information(Role = #role{guild_bag = #guild_bag{id = Gid, pid = Pid}}) ->
    #guild_secret_area{number = Number} = guild_secret_area_mgr:get_guild_secret(Gid),
    {RoleGid, RoleNumber, _PlayTime, BuyTime, _Dps, _LastUpdateTime} = var:get_var(Role, other, ?var_other_guild_secret_time, {{0, <<>>}, 0, 0, 0, 0, 0}),
    {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
    case is_pid(Pid) of
        true ->
            case BanGid =:= Gid andalso BanNumber =:= Number of
                true ->
                    {0, []};
                _ ->
                    case RoleGid =:= Gid andalso RoleNumber =:= Number of
                        true ->
                            case guild_secret_area_data:get_buy_time(BuyTime + 1) of
                                LossList when is_list(LossList) ->
                                    MaxTime = lists:max(guild_secret_area_data:get_buy_max_time()),
                                    LastTime = max(0, MaxTime - BuyTime),
                                    {LastTime, LossList};
                                _ ->
                                    {0, []}
                            end;
                        _ ->
                            {0, []}
                    end
            end;
        _ ->
            {0, []}
    end.

%%检测战斗条件
check_can_combat([], _Role, #{hp := Hp, unit_id := UnitId}) ->
    {Hp, UnitId};
check_can_combat([count | Rest], Role, Cache) ->
    case get_residue_time_information(Role) > 0 of
        true ->
            check_can_combat(Rest, Role, Cache);
        _ ->
            {false, ?T("已达到本次讨伐挑战次数上限")}
    end;
check_can_combat([formation | Other], Role, Cache = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_GUILD_SECRET_AREA_BOSS) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_can_combat(Other, Role, Cache)
    end;
check_can_combat([boss | Other], Role = #role{guild_bag = #guild_bag{id = Gid}}, Cache = #{boss_id := BossId}) ->
    Now = date:unixtime(),
    case guild_secret_area_mgr:get_guild_secret(Gid)of
        #guild_secret_area{boss_detail = #boss_detail{bid = Bid, end_time = EndTime}} when Bid =/= 0 andalso Bid =:= BossId andalso Now > EndTime ->
            {false, ?T("该Boss不在挑战时间范围内")};
        #guild_secret_area{boss_detail = #boss_detail{bid = Bid, count_time = CountTime}} when Bid =/= 0 andalso Bid =:= BossId andalso CountTime > 0 ->
            {false, ?T("该Boss已结算，不能挑战")};
        #guild_secret_area{boss_detail = #boss_detail{bid = Bid, hp = Hp, max_hp = MaxHp}} when Bid =/= 0 andalso Bid =:= BossId ->
            case Hp > 0 of
                true ->
                    check_can_combat(Other, Role, Cache#{hp => Hp});
                _ ->
                    check_can_combat(Other, Role, Cache#{hp => MaxHp})
            end;
        _ ->
            {false, ?T("不能挑战该Boss")}
    end;
check_can_combat([unit | Other], Role, Cache = #{boss_id := BossId}) ->
    case guild_secret_area_data:get_unit_id(BossId)of
        UnitId when is_integer(UnitId) ->
            check_can_combat(Other, Role, Cache#{unit_id => UnitId});
        _ ->
            {false, ?T("boss配置错误")}
    end;
check_can_combat(_, _, _) ->
    {false, ?T("参数错误")}.

%%获得boss血量
get_new_hp([], _, FightObjectList) ->
    FightObjectList;
get_new_hp([FightObject = #fight_object{}| DefendList], Hp, FightObjectList) ->
    NewFightObject = FightObject#fight_object{hp = max(Hp, 1)},
    get_new_hp(DefendList, Hp, [NewFightObject | FightObjectList]);
get_new_hp(_, _, FightObjectList) ->
    FightObjectList.

%%检测有没有资格领取阶段奖励
check_progress_reward(Role = #role{id = RId, guild_bag = #guild_bag{id = GId, pid = Pid}}) when is_pid(Pid) ->
    #guild_secret_area{boss_detail = #boss_detail{bid = Bid}, number = Number} = guild_secret_area_mgr:get_guild_secret(GId),
    {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
    case BanGid =:= GId andalso BanNumber =:= Number of
        true ->
            false;
        _ when Bid > 0 ->
            case guild_secret_area_rank:get_guild_secret_dps_list(GId, Bid) of
                DpsList when is_list(DpsList) ->
                    case lists:keyfind(RId, #role_rank.r_id, DpsList) of
                        #role_rank{} ->
                            ok;
                        _ ->
                            false
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end;
check_progress_reward(_) ->
    false.

%%执行领取阶段奖励
get_progress_reward([], Role, _) ->
    {ok, Role};
get_progress_reward([Label | Rest], Role, Args) ->
    case get_progress_reward(Label, Role, Args) of
        {ok, NewRole} ->
            get_progress_reward(Rest, NewRole, Args);
        {ok, NewRole, NewArgs} ->
            get_progress_reward(Rest, NewRole, NewArgs);
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("参数错误")}
    end;
get_progress_reward(guild, Role = #role{guild_bag = #guild_bag{id = GId, pid = Pid}}, Args = #{boss_id := BossId, order := Order}) ->
    case is_pid(Pid) of
        true ->
            #guild_secret_area{boss_detail = #boss_detail{bid = Bid, hp = Hp, max_hp = MaxHp}, number = Number} = guild_secret_area_mgr:get_guild_secret(GId),
            {BanGid, BanNumber} = var:get_var(Role, other, ?var_other_guild_secret_ban, {{0, <<>>}, 0}),
            case BossId =:= Bid andalso Bid > 0 of
                true when BanGid =:= GId andalso BanNumber =:= Number ->
                    {false, ?T("由于您在该轮讨伐开始后加入公会，因此无法领取该奖励")};
                true ->
                    BossProgress = Hp / max(1, MaxHp),
                    case guild_secret_area_data:get_progress({BossId, Order}) of
                        {Progress, RewardList} when BossProgress =< Progress / 1000 ->
                            {ok, Role, Args#{number => Number, reward => RewardList}};
                        {_, _} ->
                            {false, ?T("目前还不能领取该奖励")};
                        _ ->
                            {false, ?T("配置数据错误")}
                    end;
                _ ->
                    {false, ?T("不能领取该奖励")}
            end;
        _ ->
            {false, ?T("你没有公会")}
    end;
get_progress_reward(check_cond, Role = #role{id = RId, guild_bag = #guild_bag{id = GId}}, #{order := Order, number := Number, boss_id := BossId}) ->
    {RoleGid, RoleNumber, OldRewardList} = var:get_var(Role, other, ?var_other_guild_secret_progress_reward, {{0, <<>>}, 0, []}),
    IsMember = lists:member(Order, OldRewardList),
    case RoleGid =:= GId andalso RoleNumber =:= Number of
        true when IsMember =:= true ->
            {false, ?T("你已经领取过该奖励了")};
        true ->
            case guild_secret_area_rank:get_guild_secret_dps_list(GId, BossId) of
                DpsList when is_list(DpsList) ->
                    case lists:keyfind(RId, #role_rank.r_id, DpsList) of
                        #role_rank{} ->
                            NewRole = var:set_var(Role, other, ?var_other_guild_secret_progress_reward, {RoleGid, RoleNumber, [Order | OldRewardList]}),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("至少挑战过一次boss才可以领取哦~")}
                    end;
                _ ->
                    {false, ?T("奖励飞走了")}
            end;
        _ ->
            case guild_secret_area_rank:get_guild_secret_dps_list(GId, BossId) of
                DpsList when is_list(DpsList) ->
                    case lists:keyfind(RId, #role_rank.r_id, DpsList) of
                        #role_rank{} ->
                            NewRole = var:set_var(Role, other, ?var_other_guild_secret_progress_reward, {GId, Number, [Order]}),
                            {ok, NewRole};
                        _ ->
                            {false, ?T("至少挑战过一次boss才可以领取哦~")}
                    end;
                _ ->
                    {false, ?T("奖励飞走了")}
            end
    end;
get_progress_reward(reward, Role, #{reward := RewardList}) ->
    Gain = format:val_to_gain(RewardList, guild_secret_area),
    case role_gain:do_notice(Role, Gain) of
        {ok, GainRole} ->
            log:log_gain(Gain, Role, GainRole, ?LS("公会秘境奖励"), ?LS("公会秘境阶段奖励")),
            push(26800, GainRole),
            {ok, GainRole};
        _ ->
            {false, ?T("领取奖励失败")}
    end;
get_progress_reward(_, _, _) ->
    {false, ?T("参数错误")}.

%%战斗结束奖励
reward_combat_over(Role, Dps, BossId, HurtStatistics) ->
    case guild_secret_area_data:get_combat_reward(BossId) of
        {Coefficient, MaxCoefficient, RewardList} when is_integer(Coefficient), is_integer(MaxCoefficient), Coefficient > 0 ->
            RewardTimes = util:uceil(Dps / Coefficient),
            RealTimes = min(RewardTimes, MaxCoefficient),
            RealRewardList = [{Id, Num * RealTimes} || {Id, Num} <- RewardList],
            Gain = format:val_to_gain(RealRewardList, guild_secret_area),
            case role_gain:do(Role, Gain) of
                {ok, GainRole} ->
                    push(26809, GainRole, {?COMBAT_RESULT_WIN, RealRewardList, HurtStatistics}),
                    log:log_gain(Gain, Role, GainRole, ?LS("公会秘境奖励"), ?LS("公会秘境战斗奖励")),
                    GainRole;
                _ ->
                    ?ERR("公会秘境战斗奖励配置错误"),
                    Role
            end;
        _ ->
            ?ERR("公会秘境战斗奖励配置错误"),
            Role
    end.

%%扫荡奖励
reward_combat_over(Role, Dps, BossId) ->
    case guild_secret_area_data:get_combat_reward(BossId) of
        {Coefficient, MaxCoefficient, RewardList} when is_integer(Coefficient), is_integer(MaxCoefficient), Coefficient > 0 ->
            RewardTimes = util:uceil(Dps / Coefficient),
            RealTimes = min(RewardTimes, MaxCoefficient),
            RealRewardList = [{Id, Num * RealTimes} || {Id, Num} <- RewardList],
            Gain = format:val_to_gain(RealRewardList, guild_secret_area),
            case role_gain:do_notice(Role, Gain) of
                {ok, GainRole} ->
                    log:log_gain(Gain, Role, GainRole, ?LS("公会秘境奖励"), ?LS("公会秘境战斗奖励")),
                    GainRole;
                _ ->
                    ?ERR("公会秘境战斗奖励配置错误"),
                    Role
            end;
        _ ->
            ?ERR("公会秘境战斗奖励配置错误"),
            Role
    end.