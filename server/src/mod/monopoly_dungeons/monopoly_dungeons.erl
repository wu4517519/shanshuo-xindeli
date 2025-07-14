%%----------------------------------------------------
%% 万圣奇境boss
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_dungeons).
-behaviour(gen_server).
-export([
    update_data/2
    ,init_dungeons/1
    ,get_monopoly_dungeons_pid/1
    ,get_monopoly_dungeons/1
    ,reload/0
    ,push/3
    ,combat/6
    ,combat_over/4
    ,push/2
    ,update_boss/2
    ,gm_kill/4
]).

-export([info/2, cast/2, call/2, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("monopoly_dungeons.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("formation.hrl").
-include("unit.hrl").
-include("combat.hrl").
-include("log.hrl").
-include("avatar.hrl").
-include("var.hrl").
-include("trigger.hrl").

%% @doc gm命令
gm_kill(StageId, BossId, Dps, #role{guild_bag = #guild_bag{id = Gid, name = GName}, id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}, pid = Pid}) ->
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{leader_name = LeaderName, members_num = MembersNum, members_max = MembersMax, lev = GLev}} ->
            info(Gid, {kill, StageId, BossId, Dps, RoleId, Name, Lev, Power, FaceId, AvatarBid, GName, LeaderName, MembersNum, MembersMax, GLev, Pid});
        _ ->
            ok
    end.

%% @doc 初始化
%%init() ->
%%    #m_monopoly_dungeons{}.

%% @doc 活动更新 已废弃
%%-spec login(#role{}) -> {ok, #role{}}.
%%login(Role = #role{guild_bag = #guild_bag{id = Gid}, m_monopoly_dungeons = #m_monopoly_dungeons{camp_id = CampId, reward = RewardIdList, rank_reward = RankRewardList}}) ->
%%    %%奖励boss
%%    NewMailRole =
%%    case get_monopoly_dungeons(Gid) of
%%        #monopoly_dungeons{camp_id = CampId, stage_list = StageList} ->
%%            KillBossList = get_kill_boss(StageList, []),
%%            case KillBossList -- RewardIdList of
%%                [] ->
%%                    Role;
%%                MailIdList ->
%%                    MailRole = kill_boss(Role, CampId, MailIdList),
%%                    MailRole
%%            end;
%%        _ ->
%%            Role
%%    end,
%%    NewRankRole = #role{m_monopoly_dungeons = RankMonopolyDungeons} =
%%    case monopoly_dungeons_guild_rank:get_monopoly_dungeons_guild_rank_reward(Gid) of
%%        {_, HasRewardList} ->
%%            case [{StageId, Rank, RewardList} || {StageId, Rank, RewardList} <- HasRewardList, not lists:member(StageId, RankRewardList)] of
%%                [] ->
%%                    NewMailRole;
%%                CanRewardList when is_list(CanRewardList) ->
%%                        RankRole = reward_guild_rank(Role, CanRewardList),
%%                    RankRole
%%            end
%%    end,
%%    NewRole =
%%        case holiday_lib:get_open_holiday(NewRankRole, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
%%            #holiday{camp_id = CampId} ->
%%                NewRankRole;
%%            #holiday{camp_id = NewCampId} ->
%%                NewMonopolyDungeons = RankMonopolyDungeons#m_monopoly_dungeons{camp_id = NewCampId, reward = [], rank_reward = []},
%%                CampRole = NewRankRole#role{m_monopoly_dungeons = NewMonopolyDungeons},
%%                CampRole;
%%            _ ->
%%                NewRankRole
%%        end,
%%    {ok, NewRole}.

%% @doc 保存万圣奇境boss数据
-spec update_data(#monopoly_dungeons{}, ets|dets|all) -> ok.
update_data(G, ets) when is_record(G, monopoly_dungeons) ->
    ets:insert(monopoly_dungeons, G);
update_data(G, dets) when is_record(G, monopoly_dungeons) ->
    dets:insert(monopoly_dungeons, G);
update_data(G, all) when is_record(G, monopoly_dungeons) ->
    ets:insert(monopoly_dungeons, G),
    dets:insert(monopoly_dungeons, G);
update_data(_, _) ->
    ok.

%% @doc 启动万圣奇境boss进程
-spec init_dungeons(tuple()) -> ok.
init_dungeons(Gid) ->
    case catch ets:lookup(monopoly_dungeons, Gid) of
        [] ->
            NewData = #monopoly_dungeons{id = Gid},
            update_data(NewData, all),
            start_link(NewData);
        [MonopolyDungeons = #monopoly_dungeons{}] ->
            start_link(MonopolyDungeons);
        _ ->
            ok
    end,
    ok.

%% @doc 获取万圣奇境Boss的pid
-spec get_monopoly_dungeons_pid(pos_integer()) -> {ok, pid()} | false.
get_monopoly_dungeons_pid(Gid) ->
    case catch ets:lookup(monopoly_dungeons_pids, Gid) of
        [{Gid, Pid}] ->
            {ok, Pid};
        _ ->
            false
    end.

%% @doc 重载万圣奇境Boss
-spec reload() -> ok.
reload() ->
    monopoly_dungeons_guild_rank:info(reload),
    case catch ets:tab2list(monopoly_dungeons_pids) of
        PidList when is_list(PidList) ->
            [info(Pid, reload)|| {_, Pid} <- PidList],
            ok;
        _ ->
            ok
    end.

%% @doc 获取万圣奇境Boss信息
-spec get_monopoly_dungeons(pos_integer()) -> #monopoly_dungeons{} | false.
get_monopoly_dungeons(Gid) ->
    case catch ets:lookup(monopoly_dungeons, Gid) of
        [GM = #monopoly_dungeons{}] ->
            GM;
        _ ->
            false
    end.

%% @doc 更新Boss信息
-spec update_boss(#role{}, pos_integer()) -> ok.
update_boss(Role, StageId) ->
    push(Role, 27500, StageId),
    push(Role, 27505),
    monopoly_dungeons_guild_rank:push(Role, 27503, {StageId, ?false}),
    ok.


%% @doc 推送协议
-spec push(#role{}, pos_integer()) -> ok.
push(Role = #role{guild_bag = #guild_bag{id = Gid}}, Code = 27504) ->
    Data =
    case get_monopoly_dungeons(Gid) of
        #monopoly_dungeons{buffs = Buffs} ->
            ClientBuff = change_client_buff(Buffs, []),
            ClientBuff;
        _ ->
            []
    end,
    role:pack_send(Role, Code, {Data}),
    ok;
push(Role = #role{guild_bag = #guild_bag{id = Gid}}, Code = 27505) ->
    Data =
        case get_monopoly_dungeons(Gid) of
            #monopoly_dungeons{stage_list = StageList} ->
                {KillTime, AllTime} = count_boss_num(StageList, {0, 0}),
                {KillTime, AllTime};
            _ ->
                {0, 0}
        end,
    role:pack_send(Role, Code, Data),
    ok;
push(_, _) ->
    ok.

%% @doc 推送协议
-spec push(#role{}, pos_integer(), pos_integer()) -> ok.
push(Role = #role{guild_bag = #guild_bag{id = Gid}}, Code = 27500, Id) ->
    Data =
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{end_time = EndTime} ->
            case get_monopoly_dungeons(Gid) of
                #monopoly_dungeons{stage_list = StageList} ->
                    case lists:keyfind(Id, #dungeons_stage.id, StageList) of
                        #dungeons_stage{develop = Develop, boss_list = BossList} ->
                            ClientBossList = client_boss(Id, BossList, Develop, []),
                            NewClientBossList = follow_exchange(ClientBossList),
                            {?true, EndTime, Id, Develop, NewClientBossList};
                        _ ->
                            {?true, EndTime, Id, 0, []}
                    end;
                _ ->
                    {?true, EndTime, Id, 0, []}
            end;
        _ ->
            {?false, 0, Id, 0, []}
    end,
    role:pack_send(Role, Code, Data),
    ok;
push(Role = #role{guild_bag = #guild_bag{id = Gid}}, Code = 27502, StageId) ->
    Data =
    case get_monopoly_dungeons(Gid) of
        #monopoly_dungeons{stage_list = StageList} ->
            case lists:keyfind(StageId, #dungeons_stage.id, StageList) of
                #dungeons_stage{rank = RankList} ->
                    SortRankList = util:keys_sort([{asc, #stage_rank.unixtime}, #stage_rank.dps], RankList),
                    ClientRankList = client_rank(Role, SortRankList, 1, []),
                    {StageId, ClientRankList};
                _ ->
                    {StageId, []}
            end;
        _ ->
            {StageId, []}
    end,
    role:pack_send(Role, Code, Data),
    ok;
push(Role, Code = 27506, Data) ->
    role:pack_send(Role, Code, Data),
    ok;
push(_, _, _) ->
    ok.

%%个人排行榜转换成客户端数据
client_rank(_Role, [], _, ClientRankList) ->
    ClientRankList;
client_rank(Role, [#stage_rank{id = TarRoleId, name = Name, dps = Dps, lev = Lev, face_id = FaceId, avatar_bid = AvatarBid, power = Power} | Rest], Rank, ClientRankList) ->
    Worship = var:get_role_var_cluster(TarRoleId, other, ?var_role_var_worship_monopoly_dungeons, 0),
    WorshipStatus = role_misc:worship_status(Role, TarRoleId, ?role_worship_type_cluster_monopoly_dungeons),
    RoleRank = {TarRoleId, Name, Dps, Lev, FaceId, AvatarBid, Power, Rank, Worship, WorshipStatus},
    client_rank(Role, Rest, Rank + 1, [RoleRank | ClientRankList]);
client_rank(_Role, _, _, ClientRankList) ->
    ClientRankList.

%% @doc 挑战boss
-spec combat(pos_integer(), pos_integer(), pos_integer(), list(), pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
combat(StageId, BossId, FormationType, PosInfo, HallowsId, Role = #role{lev = Lev}) ->
    case check_can_combat([holiday, formation, boss], Role, #{statge_id => StageId, boos_id => BossId, formation => FormationType, pos_info => PosInfo, hallows_id => HallowsId}) of
        {false, Reason} ->
            {false, Reason};
        {Hp, BossBaseId, Gid, CombatBuff, GName} ->
            case combat_loss(Role) of
                {ok, Loss, LossRole} ->
                    CombatType = ?COMBAT_TYPE_MONOPOLY_DUNGEONS,
                    FormationLev = formation_lib:get_formation_lev(LossRole, FormationType),
                    FightPos = formation_lib:gen_fight_pos(PosInfo, FormationType),
                    AtkGroup0 = combat_lib:gen_fight_objects(LossRole, FightPos),
                    AtkGroup1 = [combat_lib:add_base_attr(FO, CombatBuff) || FO <- AtkGroup0],
                    AtkGroup2 = [add_main_partner_skill(FO, StageId) || FO <- AtkGroup1],
                    AtkGroup = sprite_tree:gen_fight_object(LossRole) ++ hallows_lib:gen_fight_object(LossRole, HallowsId) ++ AtkGroup2,
                    #unit_data{formation = {BFormationType, BFormationLev}, name = TarName} = unit_data:get(BossBaseId),
                    Args = #{
                        on_role_combat_end => {?MODULE, combat_over, [{StageId, BossId, Gid, GName}]}
                        ,ext_args => [{is_show_panel, false}]
                        ,formation => [{?COMBAT_GROUP_A, FormationType, FormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}]
                        ,target_role_name => TarName
                    },
                    case unit_monster:gen_fight_objects(Lev, BossBaseId) of
                        [] -> {false, ?T("怪物配置有问题")};
                        [DefendList | _] ->
                            NewDefendList = get_new_hp(DefendList, Hp, []),
                            case combat_lib:start_combat(LossRole, CombatType, AtkGroup, [NewDefendList], Args) of
                                {ok, _CombatPid} ->
                                    log:save(join, {LossRole, ?LS("功能玩法"), ?LS("圣夜奇境Boss")}),
                                    log:log_gain(Loss, Role, LossRole, ?LS("圣夜奇境Boss"), ?LS("道具消耗")),
                                    case formation:set_sys_formation(LossRole, ?FORMATION_SYS_TYPE_MONOPOLY_DUNGEONS, FormationType, PosInfo, HallowsId) of
                                        {ok, NewRole} ->
                                            TriggerRole = role_trigger:fire(#evt_monopoly_dungeon{}, NewRole),
                                            {ok, TriggerRole};
                                        _ ->
                                            TriggerRole = role_trigger:fire(#evt_monopoly_dungeon{}, LossRole),
                                            {ok, TriggerRole}
                                    end;
                                {false, Msg} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("无法发起剧情副本战斗")}
                            end
                    end;
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("发起挑战失败")}
            end
    end.

%% @doc 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
combat_over(Role = #role{id = RoleId, name = Name, lev = Lev, power = Power, face_id = FaceId, m_avatar = #m_avatar{used = AvatarBid}, pid = Pid},
    #combat_result{total_hurt = Dps, hurt_statistics_a = PartnerDpsList, hurt_statistics = HurtStatistics}, #combat{target_role_name = TargetName},
    {StageId, BossId, Gid, GName}) ->
    NewRewardList =
        case monopoly_dungeons_data:get_drop({StageId, BossId}) of
            RewardList when is_list(RewardList) ->
                RewardList;
            _ ->
                []
        end,
    Gain = format:val_to_gain(NewRewardList, monopoly_dungeons),
    GainRole =
        case role_gain:do(Role, Gain) of
            {ok, Role1} ->
                BestPartnerId =
                    case lists:reverse(lists:keysort(2, PartnerDpsList)) of
                        [{BestPartnerIdTemp, _}|_] -> BestPartnerIdTemp;
                        _ -> 0
                    end,
                push(Role1, 27506, {StageId, BossId, Dps, BestPartnerId, NewRewardList, TargetName, HurtStatistics}),
                Role1;
            _ ->
                Role
        end,
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{leader_name = LeaderName, members_num = MembersNum, members_max = MembersMax, lev = GLev}} ->
            info(Gid, {kill, StageId, BossId, Dps, RoleId, Name, Lev, Power, FaceId, AvatarBid, GName, LeaderName, MembersNum, MembersMax, GLev, Pid});
        _ ->
            info(Gid, {kill, StageId, BossId, Dps, RoleId, Name, Lev, Power, FaceId, AvatarBid, GName, <<>>, 1, 1, 1, Pid})

    end,
    {ok, GainRole}.

%% @doc boss结算发邮件 已废弃
%%-spec kill_boss(#role{}, {pos_integer(), pos_integer(), pos_integer()}) -> {ok, #role{}}.
%%kill_boss(Role = #role{m_monopoly_dungeons = MonopolyDungeons = #m_monopoly_dungeons{camp_id = CampId, reward = RewardIdList}}, {CampId, StageId, BossId}) ->
%%    case lists:member({StageId, BossId}, RewardIdList) of
%%        true ->
%%            {ok, Role};
%%        _ ->
%%            case monopoly_dungeons_data:get_reward({StageId, BossId}) of
%%                RewardList when is_list(RewardList) ->
%%                    NewMonopolyDungeons = MonopolyDungeons#m_monopoly_dungeons{reward = [{StageId, BossId} | RewardIdList]},
%%                    MonopolyRole = Role#role{m_monopoly_dungeons = NewMonopolyDungeons},
%%                    {Assets, Items} = format:split_assets_items(RewardList),
%%                    {ok, MailRole} = mail:add(MonopolyRole, {?T("圣夜奇境Boss奖励"), ?T("亲爱的冒险者大人，这是您在圣夜奇境活动中Boss结算的奖励，请查收"), Assets, Items, ?mail_monopoly_dungeons, ?day_s + date:unixtime()}),
%%                    {ok, MailRole};
%%                _ ->
%%                    {ok, Role}
%%            end
%%    end;
%%kill_boss(Role, _) ->
%%    {ok, Role}.

%% @doc IFNO信息请求
info(Gid, Info) when is_tuple(Gid) ->
    case get_monopoly_dungeons_pid(Gid) of
        {ok, Pid} ->
            info(Pid, Info);
        _ ->
            skip
    end;
info(Pid, Info) when is_pid(Pid) ->
    Pid ! Info;
info(_, _) ->
    not_pid.

%% @doc CAST信息请求
cast(Pid, Info) when is_pid(Pid)->
    gen_server:cast(Pid, Info);
cast(_, _) ->
    not_pid.

%% @doc CALL同步调用
call(Pid, Info) when is_pid(Pid) ->
    ?CALL(Pid, Info);
call(_, _) ->
    not_pid.

start_link(G = #monopoly_dungeons{id = {Gid, GSrvId}}) ->
    LocalName = list_to_atom(lists:concat(["monopoly_dungeons_", Gid, "_", bitstring_to_list(GSrvId)])),
    gen_server:start_link({local, LocalName}, ?MODULE, [G], []).

init([MonopolyDungeons = #monopoly_dungeons{id = Gid}]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:insert(monopoly_dungeons_pids, {Gid, self()}),
    self() ! reload,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, MonopolyDungeons}.

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%%加探索度
do_handle_info({add_develop, Id, AddDevelop}, MonopolyDungeons = #monopoly_dungeons{stage_list = StageList}) ->
    NewMonopolyDungeons =
    case lists:keyfind(Id, #dungeons_stage.id, StageList) of
        DungeonsStage = #dungeons_stage{develop = Develop} ->
            NewDungeonsStage = DungeonsStage#dungeons_stage{develop = AddDevelop + Develop},
            NewStageList = lists:keyreplace(Id, #dungeons_stage.id, StageList, NewDungeonsStage),
            MonopolyDungeons#monopoly_dungeons{stage_list = NewStageList};
        _ ->
            MonopolyDungeons
    end,
    update_data(NewMonopolyDungeons, all),
    {noreply, NewMonopolyDungeons};
%%活动重载
do_handle_info(reload, MonopolyDungeons = #monopoly_dungeons{camp_id = CampId, stage_list = StageList}) ->
    NewMonopolyDungeons =
    case holiday_lib:get_open_holiday([?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            MonopolyDungeons;
        #holiday{camp_id = NewCampId} ->
            MonopolyDungeons1 = init_dungeons(MonopolyDungeons, NewCampId),
            MonopolyDungeons1;
        %%活动结束要保留boss的血量数据发结算邮件 但是排行榜数据较大 所以把排行榜数据清掉
        _ ->
            NewStageList = [DungeonsStage#dungeons_stage{rank = []} || DungeonsStage <- StageList],
            MonopolyDungeons1 = MonopolyDungeons#monopoly_dungeons{stage_list = NewStageList},
            MonopolyDungeons1
    end,
    update_data(NewMonopolyDungeons, all),
    {noreply, NewMonopolyDungeons};
%%战斗结束
do_handle_info({kill, StageId, BossId, Dps, RoleId, Name, Lev, Power, FaceId, AvatarBid, GName, LeaderName, MembersNum, MembersMax, GLev, Pid}, MonopolyDungeons = #monopoly_dungeons{camp_id = CampId, id = Gid, stage_list = StageList}) ->
    NewStageList =
    case lists:keyfind(StageId, #dungeons_stage.id, StageList) of
        DungeonsStage = #dungeons_stage{boss_list = BossList, rank = Rank} ->
            {NewBossList, NewRank} =
            case lists:keyfind(BossId, #dungeons_boss.id, BossList) of
                #dungeons_boss{hp = 0} ->
                    {BossList, Rank};
                DungeonsBoss = #dungeons_boss{hp = Hp} when Hp > Dps ->
                    Rank1 = in_rank(RoleId, Name, Dps, Lev, Power, FaceId, AvatarBid, Rank),
                    monopoly_dungeons_guild_rank:in_rank(Gid, GName, StageId, Dps, LeaderName, MembersNum, MembersMax, GLev),
                    NewDungeonsBoss = DungeonsBoss#dungeons_boss{hp = Hp - Dps},
                    BossList1 = lists:keyreplace(BossId, #dungeons_boss.id, BossList, NewDungeonsBoss),
                    {BossList1, Rank1};
                DungeonsBoss = #dungeons_boss{hp = Hp} ->
                    count_boss_reward(Gid, CampId, StageId, BossId),
                    Rank1 = in_rank(RoleId, Name, Hp, Lev, Power, FaceId, AvatarBid, Rank),
                    monopoly_dungeons_guild_rank:in_rank(Gid, GName, StageId, Hp, LeaderName, MembersNum, MembersMax, GLev),
                    NewDungeonsBoss = DungeonsBoss#dungeons_boss{hp = 0},
                    BossList1 = lists:keyreplace(BossId, #dungeons_boss.id, BossList, NewDungeonsBoss),
                    {BossList1, Rank1};
                _ ->
                    {BossList, Rank}
            end,
            NewDungeonsStage = DungeonsStage#dungeons_stage{boss_list = NewBossList, rank = NewRank},
            StageList1 = lists:keyreplace(StageId, #dungeons_stage.id, StageList, NewDungeonsStage),
            StageList1;
        _ ->
            StageList
    end,
    NewMonopolyDungeons = MonopolyDungeons#monopoly_dungeons{stage_list = NewStageList},
    update_data(NewMonopolyDungeons, all),
    role:apply(async, Pid, {?MODULE, update_boss, [StageId]}),
    {noreply, NewMonopolyDungeons};
%%大富翁加buff
do_handle_info({buff, AddBuffList, Pid}, MonopolyDungeons = #monopoly_dungeons{buffs = BuffList}) ->
    NewBuffList = mix_buff(AddBuffList, BuffList),
    NewMonopolyDungeons = MonopolyDungeons#monopoly_dungeons{buffs = NewBuffList},
    update_data(NewMonopolyDungeons, all),
    role:apply(async, Pid, {?MODULE, push, [27504]}),
    {noreply, NewMonopolyDungeons};
%%gm刷新
do_handle_info(gm_update, MonopolyDungeons = #monopoly_dungeons{}) ->
    NewMonopolyDungeons =
    case holiday_lib:get_open_holiday([?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{camp_id = CampId} ->
            MonopolyDungeons1 = init_dungeons(MonopolyDungeons, CampId),
            MonopolyDungeons1;
        _ ->
            MonopolyDungeons
    end,
    update_data(NewMonopolyDungeons, all),
    {noreply, NewMonopolyDungeons};
%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%初始化boss
init_dungeons(MonopolyDungeons, NewCampId) ->
    BossList = monopoly_dungeons_data:get_boss_list(),
    NewStageList = init_boss(BossList, []),
    NewMonopolyDungeons = MonopolyDungeons#monopoly_dungeons{camp_id = NewCampId, stage_list = NewStageList, buffs = []},
    NewMonopolyDungeons.

%%初始化boss
init_boss([], OldStageList) ->
    OldStageList;
init_boss([{StageId, Id, BaseId} | Rest], OldStageList) ->
    case lists:keyfind(StageId, #dungeons_stage.id, OldStageList) of
        DungeonsStage = #dungeons_stage{boss_list = BossList} ->
            NewHp = unit_monster:get_boss_hp_max(BaseId),
            DungeonsBoss = #dungeons_boss{id = Id, base_id = BaseId, hp = NewHp, max_hp = NewHp},
            NewBossList = lists:keystore(Id, #dungeons_boss.id, BossList, DungeonsBoss),
            NewDungeonsStage = DungeonsStage#dungeons_stage{boss_list = NewBossList},
            NewStageList = lists:keyreplace(StageId, #dungeons_stage.id, OldStageList, NewDungeonsStage),
            init_boss(Rest, NewStageList);
        _ ->
            NewHp = unit_monster:get_boss_hp_max(BaseId),
            DungeonsBoss = #dungeons_boss{id = Id, base_id = BaseId, hp = NewHp, max_hp = NewHp},
            DungeonsStage = #dungeons_stage{id = StageId, boss_list = [DungeonsBoss]},
            NewStageList = lists:keystore(StageId, #dungeons_stage.id, OldStageList, DungeonsStage),
            init_boss(Rest, NewStageList)
    end;
init_boss(_, OldStageList) ->
    OldStageList.

%%转换成客户端数据
client_boss(_, [], _, ClientBossList) ->
    ClientBossList;
client_boss(Id, [#dungeons_boss{id = BossId, hp = Hp, max_hp = MaxHp} | Rest], Develop, ClientBossList) ->
    case monopoly_dungeons_data:get_boss_develop({Id, BossId}) of
        LimitDevelop when is_integer(LimitDevelop), Develop >= LimitDevelop ->
            case Hp > 0 of
                true ->
                    client_boss(Id, Rest, Develop, [{BossId, 2, Hp, MaxHp} | ClientBossList]);
                _ ->
                    client_boss(Id, Rest, Develop, [{BossId, 3, Hp, MaxHp} | ClientBossList])
            end;
        _ ->
            client_boss(Id, Rest, Develop, [{BossId, 1, Hp, MaxHp} | ClientBossList])
    end;
client_boss(_, _, _, ClientBossList) ->
    ClientBossList.

%%战斗检查
check_can_combat([], _, #{hp := Hp, base_id := BossBaseId, guild_id := Gid, buff := CombatBuff, guild_name := GName}) ->
    {Hp, BossBaseId, Gid, CombatBuff, GName};
check_can_combat([holiday | Rest], Role, Args) ->
    case holiday_lib:get_open_holiday(Role, [?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
        #holiday{} ->
            check_can_combat(Rest, Role, Args);
        _ ->
            {false, ?T("活动没开始")}
    end;
check_can_combat([formation | Rest], Role, Args = #{formation := FormationType, pos_info := PosInfo, hallows_id := HallowsId}) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId, ?FORMATION_SYS_TYPE_MONOPOLY_DUNGEONS) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, _NewPosInfo} ->
            check_can_combat(Rest, Role, Args)
    end;
check_can_combat([boss | Rest], Role = #role{guild_bag = #guild_bag{id = Gid, name = GName}}, Args = #{statge_id := StageId, boos_id := BossId}) ->
    case get_monopoly_dungeons(Gid) of
        #monopoly_dungeons{stage_list = StageList, buffs = BuffList} ->
            case lists:keyfind(StageId, #dungeons_stage.id, StageList) of
                #dungeons_stage{boss_list = BossList, develop = Develop} ->
                    case monopoly_dungeons_data:get_boss_develop({StageId, BossId}) of
                        LimitDevelop when is_integer(LimitDevelop), Develop >= LimitDevelop ->
                            case lists:keyfind(BossId, #dungeons_boss.id, BossList) of
                                #dungeons_boss{hp = 0, max_hp = MaxHp, base_id = BossBaseId} ->
                                    NewBossList = [1 || #dungeons_boss{hp = 0} <- BossList],
                                    [FollowId] = ?monopoly_follow_combat_id,
                                    case length(NewBossList) =:= length(BossList) of
                                        true when FollowId =:= BossId ->
                                            check_can_combat(Rest, Role, Args#{hp => MaxHp, base_id => BossBaseId, guild_id => Gid, buff => BuffList, guild_name => GName});
                                        _ ->
                                            {false, ?T("Boss已被击败")}
                                    end;
                                #dungeons_boss{base_id = BossBaseId, hp = Hp} ->
                                    check_can_combat(Rest, Role, Args#{hp => Hp, base_id => BossBaseId, guild_id => Gid, buff => BuffList, guild_name => GName});
                                _ ->
                                    {false, ?T("没有该Boss")}
                            end;
                        _ ->
                            {false, ?T("该Boss还没解锁")}
                    end;
                _ ->
                    {false, ?T("没有该Boss")}
            end;
        _ ->
            {false, ?T("你没有公会,不能挑战")}
    end;
check_can_combat(_, _, _) ->
    {false, ?T("参数错误")}.

%%战斗资产扣除
combat_loss(Role) ->
    [CombatId] = ?monopoly_combat_id,
    Loss = format:val_to_loss([{CombatId, 1}], holiday_item),
    case role_gain:do(Role, Loss) of
        {ok, LossRole} ->
            {ok, Loss, LossRole};
        _ ->
            {false, ?T("道具不足")}
    end.

%%获得boss血量
get_new_hp([], _, FightObjectList) ->
    FightObjectList;
get_new_hp([FightObject = #fight_object{}| DefendList], Hp, FightObjectList) ->
    NewFightObject = FightObject#fight_object{hp = max(Hp, 1)},
    get_new_hp(DefendList, Hp, [NewFightObject | FightObjectList]);
get_new_hp(_, _, FightObjectList) ->
    FightObjectList.

%%将Buff加起来
mix_buff([], BuffList) ->
    BuffList;
mix_buff([{Buff, Num} | Rest], BuffList) ->
    case lists:keyfind(Buff, 1, BuffList) of
        {_, OldNum} ->
            MaxNumList = ?monopoly_buff_max,
            NewNum =
            case lists:keyfind(Buff, 1, MaxNumList) of
                {_, MaxNum} ->
                    min(MaxNum, OldNum + Num);
                _ ->
                    OldNum + Num
            end,
            NewBuffList = lists:keyreplace(Buff, 1, BuffList, {Buff, NewNum}),
            mix_buff(Rest, NewBuffList);
        _ ->
            mix_buff(Rest, [{Buff, Num} | BuffList])
    end;
mix_buff(_, BuffList) ->
    BuffList.


%%%%获得随机buff
%%rand_buff(Num, _, BuffList) when Num < 1 ->
%%    BuffList;
%%rand_buff(Num, AddNum, BuffList) when is_integer(Num) ->
%%    BuffId = util:rand_list([?monopoly_buff_atk, ?monopoly_buff_hp]),
%%    case lists:keyfind(BuffId, 1, BuffList) of
%%        {_, OldNum} ->
%%            NewNum = OldNum + AddNum,
%%            NewBuffList = lists:keyreplace(BuffId, 1, BuffList, {BuffId, NewNum}),
%%            rand_buff(Num - 1, AddNum, NewBuffList);
%%        _ ->
%%            rand_buff(Num - 1, AddNum, [{BuffId, AddNum} | BuffList])
%%    end;
%%rand_buff(_, _, BuffList)->
%%    BuffList.
%%
%%%%获得指定buff
%%assign_buff(_, Num, _, BuffList) when Num < 1 ->
%%    BuffList;
%%assign_buff(BuffId, Num, AddNum, BuffList) when is_integer(Num) ->
%%    case lists:keyfind(BuffId, 1, BuffList) of
%%        {_, OldNum} ->
%%            NewNum = OldNum + AddNum,
%%            NewBuffList = lists:keyreplace(BuffId, 1, BuffList, {BuffId, NewNum}),
%%            rand_buff(Num - 1, AddNum, NewBuffList);
%%        _ ->
%%            rand_buff(Num - 1, AddNum, [{BuffId, AddNum} | BuffList])
%%    end;
%%assign_buff(_, _, _, BuffList)->
%%    BuffList.


%%获得被击杀的boss列表
%%get_kill_boss([], KillBossList) ->
%%    KillBossList;
%%get_kill_boss([#dungeons_stage{id = StageId, boss_list = BossList} | Rest], KillBossList) ->
%%    StageBossList = [{StageId, BossId} || #dungeons_boss{id = BossId, hp = 0} <- BossList],
%%    get_kill_boss(Rest, StageBossList ++ KillBossList);
%%get_kill_boss(_, KillBossList) ->
%%    KillBossList.

%%操作boss结算发邮件
%%kill_boss(Role, _, []) ->
%%    Role;
%%kill_boss(Role, CampId, [{StageId, BossId} | Rest]) ->
%%    {ok, MailRole} = kill_boss(Role, {CampId, StageId, BossId}),
%%    kill_boss(MailRole, CampId, Rest);
%%kill_boss(Role, _, _) ->
%%    Role.

%%判断是否要改成追击状态
follow_exchange(ClientBossList) ->
    [BossId] = ?monopoly_follow_combat_id,
    KillBossList = [Id || {Id, 3, _, _} <- ClientBossList],
    case length(ClientBossList) =:= length(KillBossList) of
        true ->
            case lists:keyfind(BossId, 1, ClientBossList) of
                {BossId, _, Hp, MaxHp} ->
                    NewClientBossList = lists:keyreplace(BossId, 1, ClientBossList, {BossId, 4, Hp, MaxHp}),
                    NewClientBossList;
                _ ->
                    ClientBossList
            end;
        _ ->
            ClientBossList
    end.

%%上榜
in_rank(RoleId, Name, Dps, Lev, Power, FaceId, AvatarBid, Rank) ->
    case lists:keyfind(RoleId, #stage_rank.id, Rank) of
        StageRank = #stage_rank{dps = OldDps} ->
            NewStageRank = StageRank#stage_rank{name = Name, lev = Lev, power = Power, face_id = FaceId, avatar_bid = AvatarBid, dps = OldDps + Dps, unixtime = date:unixtime()},
            NewRank = lists:keyreplace(RoleId, #stage_rank.id, Rank, NewStageRank),
            NewRank;
        _ ->
            NewStageRank = #stage_rank{id = RoleId, name = Name, dps = Dps, unixtime = date:unixtime(), lev = Lev, power = Power, face_id = FaceId, avatar_bid = AvatarBid},
            NewRank = lists:keystore(RoleId, #stage_rank.id, Rank, NewStageRank),
            NewRank
    end.

%%奖励公会排行榜奖励
%%reward_guild_rank(Role, []) ->
%%    Role;
%%reward_guild_rank(Role, [{StageId, Rank, RewardList} | Rest]) ->
%%    {ok, NewRole} = monopoly_dungeons_guild_rank:stage_rank(Role, {StageId, Rank, RewardList}),
%%    reward_guild_rank(NewRole, Rest);
%%reward_guild_rank(Role, _) ->
%%    Role.

%%boss被击杀后发奖励
count_boss_reward(Gid, CampId, StageId, BossId) ->
    case guild_lib:elem(Gid, #guild.members) of
        {ok, Members = [_ | _]} ->
            Fun1 = fun(#guild_member{id = MemId}) ->
                {RoleCampId, RoleBossReward, RoleGuildReward} = var:get_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {0, [], []}),
                case RoleCampId =:= CampId of
                    true ->
                        case lists:member({StageId, BossId}, RoleBossReward) of
                            true ->
                                ok;
                            _ ->
                                case monopoly_dungeons_data:get_reward({StageId, BossId}) of
                                    RewardList when is_list(RewardList) ->
                                        {Assets, Items} = format:split_assets_items(RewardList),
                                        Content = ?T("亲爱的冒险者大人，这是您在圣夜奇境活动中Boss结算的奖励，请查收"),
                                        Mail = {?T("圣夜奇境Boss奖励"), Content, Assets, Items, "圣夜奇境"},
                                        mail:send(MemId, Mail),
                                        var:set_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {RoleCampId, [{StageId, BossId} | RoleBossReward], RoleGuildReward});
                                    _ ->
                                        ok
                                end
                        end;
                    _ ->
                        case monopoly_dungeons_data:get_reward({StageId, BossId}) of
                            RewardList when is_list(RewardList) ->
                                {Assets, Items} = format:split_assets_items(RewardList),
                                Content = ?T("亲爱的冒险者大人，这是您在圣夜奇境活动中Boss结算的奖励，请查收"),
                                Mail = {?T("圣夜奇境Boss奖励"), Content, Assets, Items, "圣夜奇境"},
                                mail:send(MemId, Mail),
                                var:set_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {CampId, [{StageId, BossId}], []});
                            _ ->
                                ok
                        end
                end
                   end,
            MemIds = [MemIdT || #guild_member{id = MemIdT} <- Members],
            room_feat_mgr:info({monopoly_dungeons_kill, MemIds}),
            lists:map(Fun1, Members);
        _ ->
            skip
    end.

%%给主题英雄加buff
add_main_partner_skill(FO = #fight_object{object_type = ?FIGHT_TYPE_PARTNER, object_bid = BaseId, passive_skills = PassiveSkills}, StageId) ->
    case monopoly_dungeons_data:get_main_buff(StageId) of
        {PartnerList, SkillList} ->
            case lists:member(BaseId, PartnerList) of
                true ->
                    AddPassiveSkills = [skill_data:get_skill(AddSkillId) || AddSkillId <- SkillList, is_integer(AddSkillId)],
                    FO#fight_object{passive_skills = PassiveSkills ++ AddPassiveSkills};
                _ ->
                    FO
            end;
        _ ->
            FO
    end;
add_main_partner_skill(FO, _) ->
    FO.

%%计算Boss击杀数量
count_boss_num([], {OldKillTime, OldAllTime}) ->
    {OldKillTime, OldAllTime};
count_boss_num([#dungeons_stage{boss_list = BossList} | Rest], {OldKillTime, OldAllTime}) ->
    {KillTime, AllTime} = count_boss_num1(BossList, {OldKillTime, OldAllTime}),
    count_boss_num(Rest, {KillTime, AllTime});
count_boss_num(_, {OldKillTime, OldAllTime}) ->
    {OldKillTime, OldAllTime}.

%%计算Boss击杀数量
count_boss_num1([], {KillTime, AllTime}) ->
    {KillTime, AllTime};
count_boss_num1([#dungeons_boss{hp = 0} | Rest], {KillTime, AllTime}) ->
    count_boss_num1(Rest, {KillTime + 1, AllTime + 1});
count_boss_num1([_ | Rest], {KillTime, AllTime}) ->
    count_boss_num1(Rest, {KillTime, AllTime + 1});
count_boss_num1(_, {KillTime, AllTime}) ->
    {KillTime, AllTime}.

%%buff转换成客户端数据
change_client_buff([], ClientBuff) ->
    ClientBuff;
change_client_buff([{atk_per, Val} | Rest], ClientBuff) ->
    case lists:keyfind(?monopoly_buff_atk, 1, ClientBuff) of
        {_, OldVal} ->
            change_client_buff(Rest, [{?monopoly_buff_atk, OldVal + Val} | ClientBuff]);
        _ ->
            change_client_buff(Rest, [{?monopoly_buff_atk, Val} | ClientBuff])
    end;
change_client_buff([{hp_max_per, Val} | Rest], ClientBuff) ->
    case lists:keyfind(?monopoly_buff_hp, 1, ClientBuff) of
        {_, OldVal} ->
            change_client_buff(Rest, [{?monopoly_buff_hp, OldVal + Val} | ClientBuff]);
        _ ->
            change_client_buff(Rest, [{?monopoly_buff_hp, Val} | ClientBuff])
    end;
change_client_buff([{atk, Val} | Rest], ClientBuff) ->
    case lists:keyfind(?monopoly_buff_atk, 1, ClientBuff) of
        {_, OldVal} ->
            change_client_buff(Rest, [{?monopoly_buff_atk, OldVal + Val} | ClientBuff]);
        _ ->
            change_client_buff(Rest, [{?monopoly_buff_atk, Val} | ClientBuff])
    end;
change_client_buff([{hp_max, Val} | Rest], ClientBuff) ->
    case lists:keyfind(?monopoly_buff_hp, 1, ClientBuff) of
        {_, OldVal} ->
            change_client_buff(Rest, [{?monopoly_buff_hp, OldVal + Val} | ClientBuff]);
        _ ->
            change_client_buff(Rest, [{?monopoly_buff_hp, Val} | ClientBuff])
    end;
change_client_buff(_, ClientBuff) ->
    ClientBuff.
