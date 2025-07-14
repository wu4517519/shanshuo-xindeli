%%----------------------------------------------------
%% 组队活动玩法
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_arena_team_lib).
-export([
    login/1
    ,login_out/1
    ,init/0
    ,do_open_fire/1
    ,do_close_fire/1
    ,push_base/1
    ,is_open/1
    ,invite/2
    ,invite_handle/2
    ,apply_invite/3
    ,get_invite/1
    ,clear_invite/1
    ,handle_apply_invite/2
    ,invite_join_list/1

    ,search/2
    ,quit_team/1
    ,team_change_leader/2

    ,get_friend_list/1
    ,apply_do_get_friend_list/2

    ,push_save_sys_formation/1

    ,get_recommend_list/1
    ,do_get_recommend_list/3
    ,apply_get_recommend_list/2

    ,match/1
    ,ref_match/1
    ,match_over/2
    ,match_confirm/1

    ,combat/2
    ,combat_pos_info_cache/2
    ,auto_combat/1
    ,do_next_combat/4
    ,do_combat2/1
    ,do_combat_over/3
    ,apply_do_combat_over/2
    ,apply_team_combat_over/1

    ,del_count/1
    ,apply_del_count/1
    ,buy_count/1

    ,get_rank/3

    ,set_max_score/3
    ,calc_lev_award/1
    ,get_lev_award/2

    ,enter/1
]).
-export([
    gm_get_base_power/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("role_match.hrl").
-include("var.hrl").
-include("holiday_arena_team.hrl").
-include("friend.hrl").
-include("combat.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("sprite.hrl").
-include("log.hrl").
-include("gain.hrl").
-include("timer.hrl").
-include("trigger.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc gm查看标准战力
gm_get_base_power(Role = #role{id = RoleId}) ->
    MainId = holiday_arena_team_db:get_main_id(RoleId, 1),
    BasePower = case catch cluster_lib:call(MainId, ets, lookup, [holiday_arena_team_other, base_power]) of
                    [{_, BasePowerT} | _] -> BasePowerT;
                    _ -> 0
                end,

    BasePower.

%% @doc 初始化
init() ->
    #m_holiday_arena_team{}.

%% @doc 登录时处理
-spec login(#role{}) -> ok.
login(Role = #role{id = RoleId, m_holiday_arena_team = #m_holiday_arena_team{period = OldPeriod, is_mail = IsMail}}) ->
    case is_open(Role) of
        {true, Period, _} when Period =/= OldPeriod ->
            {ok, Role1} = case IsMail of
                              ?false -> do_close_mail(Role);
                              _ -> {ok, Role}
                          end,
            {ok, NewRole} = do_init_new_period(Role1, Period),
            holiday_arena_team_mgr:sync_role(NewRole, online),
            NRole = do_2020_04_04_add_count(NewRole),
            {ok, NRole};
        {true, Period, _} ->
            PutLogId = get_new_log_id(RoleId),
            case PutLogId =/= var:get_var(Role, other, ?var_other_holiday_arena_team_log_id, 0) of
                true -> put(holiday_arena_team_log_point, ?true);
                _ -> skip
            end,
            holiday_arena_team_mgr:sync_role(Role, online),

            NRole = do_2020_04_04_add_count(Role),

            {ok, NRole};
        _ when IsMail == ?false ->
            {ok, Role1} = do_close_mail(Role),
            {ok, Role1};
        _ ->
            {ok, Role}
    end.
do_2020_04_04_add_count(Role = #role{id = Id}) ->
    Now = date:unixtime(),
    IsDo20200404 = var:get_var(Role, other, ?var_other_2020_4_4_holiday_arena_team_flag, ?false),
    case Now >= 1586016000 andalso Now < 1586102400 andalso (IsDo20200404 == ?false) of
        true ->
            LogCount = min(4, get_log_count(Id)),
            NewCount = max(0, 6-LogCount),
            var:set_role_var(Id, day, ?var_role_day_var_holiday_arena_team_count, max(0, NewCount)),
            {_, NRole} = 
            case NewCount > 2 of 
                true ->
                    mail:add(Role, {?T("特殊维护的协力段位赛补偿"), ?T("您好，为表达对全国各族人民抗击新冠肺炎疫情斗争牺牲烈士和逝世同胞的深切哀悼，响应国务院全国停止公共娱乐活动号召，游戏已于4月4日暂停服务一日。现已将4月4日未使用的次数为您补回，请到玩法活动内查看。给您带来不便敬请谅解，祝您游戏愉快！"), [], [], ?T("特殊维护的协力段位赛补偿"), ?day_s + date:unixtime()});
                _ -> {ok, Role} 
            end,
            ?INFO("[~ts] 日志记录次数为：~w, 当前设置的次数为:~w", [Role#role.name, LogCount, NewCount]),
            var:set_var(NRole, other, ?var_other_2020_4_4_holiday_arena_team_flag, ?true);
        _ ->
            Role
    end.
get_log_count(Id) ->
    case repair_data:get_4_5(Id) of
        Count when is_integer(Count) -> Count;
        _ -> 0
    end.
%% @doc 登录时处理
-spec login_out(#role{}) -> ok.
login_out(Role = #role{id = RoleId}) ->
    PutLogId = get_new_log_id(RoleId),
    NRole = var:set_var(Role, other, ?var_other_holiday_arena_team_log_id, PutLogId),
    {ok, NRole}.
get_new_log_id(RoleId) ->
    #role_holiday_arena_team_log{list = L} = holiday_arena_team_db:get_role_log(RoleId),
    case L of
        [#holiday_arena_team_log{id = LogId} | _] -> LogId;
        _ -> 0
    end.
do_init_new_period(Role = #role{id = RoleId, m_holiday_arena_team = M = #m_holiday_arena_team{}}, Period) ->
    AllAwardIds = holiday_arena_team_data:get_all_lev_award(),
    RankL = case catch ets:lookup(holiday_arena_team_other, init_role_score_data) of
                [{_, L} | _] -> L;
                _ -> []
            end,
    {InitScore, InitScoreLev} = list_util:keyfind(RoleId, RankL, {1000, 1}),
    AwardLists = [{Id, util:if_true(InitScoreLev >= Id, 1, 0)} || Id <- AllAwardIds],
    NewM = M#m_holiday_arena_team{
        period = Period
        ,award_lists = AwardLists
        ,old_data = [M#m_holiday_arena_team{old_data = []}]
        ,is_mail = ?false
    },
    NewRole = Role#role{m_holiday_arena_team = NewM},
    var:set_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {InitScore, InitScoreLev}),
    {ok, NewRole}.

%% @doc 变更阵容时修改自身的布阵数据
-spec push_save_sys_formation(#role{}) -> #role{}.
push_save_sys_formation(NRole = #role{id = RoleId, m_sprite_tree = #m_sprite_tree{break_lev = SpriteBreak, all_attr = SpriteAttr}, m_holiday_arena_team = M = #m_holiday_arena_team{atk_defens = AtkDefense}}) ->
    case lists:keyfind(RoleId, #holiday_arena_team_defense_role.id, AtkDefense) of
        Data = #holiday_arena_team_defense_role{} ->
            #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(NRole, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            TeamPower = formation:get_sys_formation_power(NRole, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            TeamPartners = to_team_partner(NRole, PosInfo),
            {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(NRole, HallowsId),
            HallowRefine = hallows_lib:get_hallows_refine(NRole, HallowsId),
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(NRole, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            NewData =
            Data#holiday_arena_team_defense_role{
                formation_type = FormationType
                ,hallows_id = HallowsId
                ,hallows_lev = HallowsLev
                ,hallows_skill_lev = HallowsSkillLev
                ,hallows_look_id = HallowsLookId
                ,hallows_lucky = HallowsLucky
                ,hallows_seal = HallowsSeal
                ,hallows_refine = HallowRefine
                ,hallows_all_look_ids = HallowsLookIds

                ,sprite_breka_lev = SpriteBreak
                ,sprite_lev = SpriteLev
                ,sprites = Sprites
                ,sprite_attr = SpriteAttr

                ,partner_infos = TeamPartners
                ,power = TeamPower
            },
            sys_conn:pack_send(29021, {NewData}),
            NewM = M#m_holiday_arena_team{atk_defens = lists:keystore(RoleId, #holiday_arena_team_defense_role.id, AtkDefense, NewData)},
            NewRole = NRole#role{m_holiday_arena_team = NewM},
            holiday_arena_team_mgr:sync_role(NewRole, online),
            NewRole;
        _ ->
            NRole
    end.
% 生成队伍成员伙伴格式
to_team_partner(#role{partner_bag = #partner_bag{partner_list = PartnerList}}, PartnerId) ->
    to_team_partner(PartnerList, PartnerId);
to_team_partner(#role_robot{partners = PartnerList}, PartnerId) ->
    to_team_partner(PartnerList, PartnerId);
to_team_partner(PartnerList, PartnerIds) when is_list(PartnerIds) ->
    [begin
         #partner{bid = Bid, use_skin = SkinId, all_attr = Attr, dower_skill = DowerSkill, set_skills = SetSkill, lev = Lev, break_lev = BreakLev, star = Star, power = Power, resonate_lev = ResonateLev} = lists:keyfind(Id, #partner.id, PartnerList),
         #holiday_arena_team_partners_info{attr = Attr, dower_skill = DowerSkill, set_skill = SetSkill, id = Id, pos = Pos, bid = Bid, lev = Lev,  break_lev = BreakLev, star = Star, power = Power, use_skin = SkinId, resonate_lev = ResonateLev}
     end || #formation_pos{id = Id, pos = Pos} <- PartnerIds].

%% @doc 活动开启/关闭时处理
-spec do_open_fire(#role{}) -> {ok, #role{}}.
do_open_fire(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{period = OldPeriod}}) ->    %% 活动开启
    case is_open(Role) of
        {true, Period, _} when Period =/= OldPeriod ->
            {ok, NewRole} = do_init_new_period(Role, Period),
            holiday_arena_team_mgr:sync_role(NewRole, online),
            {ok, NewRole};
        {true, Period, _} ->
            {ok, Role};
        _ ->
            {ok, Role}
    end.

%% @doc 活动开启/关闭时处理
-spec do_close_fire(#role{}) -> {ok, #role{}}.
do_close_fire(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{period = OldPeriod, is_mail = IsMail}}) ->    %% 活动开启
    case is_open(Role) of
        {true, Period, _} when Period =/= OldPeriod ->
            {ok, Role1} = case IsMail of
                              ?false ->
                                  do_close_mail(Role);
                              _ -> {ok, Role}
                          end,
            {ok, NewRole} = do_init_new_period(Role1, Period),
            holiday_arena_team_mgr:sync_role(NewRole, online),
            {ok, NewRole};
        {true, Period, _} ->
            {ok, Role};
        _ when IsMail == ?false ->
            {ok, Role1} = do_close_mail(Role),
            {ok, Role1};
        _ ->
            {ok, Role}
    end.

do_close_mail(Role = #role{id = RoleId, m_holiday_arena_team = M = #m_holiday_arena_team{award_lists = AwardLists}}) ->
    {_, MaxScoreLev} = var:get_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {1000, 1}),
    AllAwardIds = holiday_arena_team_data:get_all_lev_award(),
    Fun = fun(AwardId, {Acc, Acc2}) ->
        case holiday_arena_team_data:get_lev_award(AwardId) of
            Award = [_ | _] ->
                State =
                    case catch list_util:keyfind(AwardId, AwardLists, 0) of
                        0 when MaxScoreLev >= AwardId -> 1;
                        1 -> 1;
                        StateT when is_integer(StateT) -> StateT;
                        _ -> 0
                    end,
                case State of
                    1 -> {[{AwardId, State} | Acc], item_lib:merge(Award, Acc2)};
                    _ -> {[{AwardId, State} | Acc], Acc2}
                end;
            _ ->
                {Acc, Acc2}
        end
    end,
    {NewAwardListT, RewardList} = lists:foldl(Fun, {[], []}, AllAwardIds),
    var:set_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {1000, 1}),
    NewAwardList = [{AwardIdT, 2} || {AwardIdT, _} <- NewAwardListT],
    NewM = M#m_holiday_arena_team{award_lists = NewAwardList, is_mail = ?true},
    NRole = Role#role{m_holiday_arena_team = NewM},
    ?INFO("[~ts] ~w补发未领取的奖励:~w", [Role#role.name, RoleId, {NewAwardListT, RewardList}]),
    case RewardList of
        [_|_] ->
            {Assets, Items} = format:split_assets_items(RewardList),
            {ok, NewRole} = mail:add(NRole, {?T("协力段位赛段位首达奖励补发"), ?T("亲爱的冒险者大人，协力段位赛已结束，以下是您未领取的段位首达奖励，请查收！"), Assets, Items, ?T("协力段位赛段位首达奖励补发"), ?day_s + date:unixtime()}),
            {ok, NewRole};
        _ ->
            {ok, NRole}
    end.

%% @doc 登录时处理
-spec push_base(#role{}) -> {ok, #role{}}.
push_base(Role = #role{id = RoleId, m_holiday_arena_team = M = #m_holiday_arena_team{award_lists = AwardLists, period = OldPeriod}}) ->
    case is_open(Role) of
        {true, Period, EndTime} when OldPeriod =/= Period ->
            {ok, NewRole} = do_init_new_period(Role, Period),
            holiday_arena_team_mgr:sync_role(NewRole, online),
            push_base(NewRole);
        {true, Period, EndTime} ->
            State = ?true,
            CombatCount = var:get_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, holiday_arena_team_data:get_const(team_battle_free)),
            BuyCount = var:get_var(Role, day, ?var_day_holiday_arena_team_buy_count, 0),
            TeamMateIds = holiday_arena_team_db:get_teammate_info(RoleId),
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            Ids = [Id || {Id, _, _}<- TeamMateIds],
            TeamRoles = case catch cluster_lib:call(MainId, holiday_arena_team_db, get_role_list, [Ids]) of
                RankInfosT when is_list(RankInfosT) -> RankInfosT;
                _ -> []
            end,
            case get(holiday_arena_team_login_score) of
                undefined ->
                    case lists:keyfind(RoleId, #holiday_arena_team_member.id, TeamRoles) of
                        #holiday_arena_team_member{score_lev = ScoreLev} -> put(holiday_arena_team_login_score, ScoreLev);
                        _ -> skip
                    end;
                _ -> skip
            end,
            {_, MaxScoreLev} = var:get_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {1000, 1}),
            AllAwardIds = holiday_arena_team_data:get_all_lev_award(),
            Fun = fun(AwardId, Acc) ->
                case catch list_util:keyfind(AwardId, AwardLists, 0) of
                    0 when MaxScoreLev >= AwardId -> [{AwardId, 1} | Acc];
                    StateT when is_integer(StateT) -> [{AwardId, StateT} | Acc];
                    _ -> [{AwardId, 0} | Acc]
                end
            end,
            NewAwardList = lists:foldl(Fun, [], AllAwardIds),
            TeamCombatCount = case  holiday_arena_team_db:has_team(RoleId) of
                                  TeamRoleId = {_, TeamSid} ->
                                      case catch cluster_lib:call(TeamSid, var, get_role_var, [TeamRoleId, day, ?var_role_day_var_holiday_arena_team_count, holiday_arena_team_data:get_const(team_battle_free)]) of
                                          Count when is_integer(Count) -> Count;
                                          _ -> 0
                                      end;
                                  _ -> 0
                              end,
            sys_conn:pack_send(29000, {EndTime, State, CombatCount, BuyCount, TeamRoles, NewAwardList, TeamCombatCount}),
            {ok, Role#role{m_holiday_arena_team = M#m_holiday_arena_team{award_lists = NewAwardList}}};
        _ ->
            sys_conn:pack_send(29000, {0, 0, 0, 0, [], [], 0}),
            {ok, Role}
    end.

%% @doc 搜索玩家
-spec search(#role{}, binary()) -> ok.
search(Role = #role{id = RoleId}, Name) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            Opt = #{conds => [#{type => name, name => Name, min_lev => holiday_arena_team_data:get_const(team_open_lev)}]},
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            ConnPid = get('@conn_pid'),
            erlang:spawn(fun() -> do_search(ConnPid, Opt, MainId) end);
        _ ->
            notice:alert(?T("活动未开启")),
            sys_conn:pack_send(29001, {[]})
    end.
do_search(ConnPid, Opt, MainId) ->
    MainSrvList = holiday_arena_team_db:get_main_srv_list(),
    Fun = fun(Sid, Acc) ->
        case cluster_lib:call(Sid, role_match, search, [Opt]) of
            {ok, _, L} -> L ++ Acc;
            _ -> Acc
        end
    end,
    L = lists:foldl(Fun, [], MainSrvList),
    Ids = [Id || #role_match{id = Id} <- L],
    TeamRoles = case catch cluster_lib:call(MainId, holiday_arena_team_db, get_role_list, [Ids]) of
                    RankInfosT when is_list(RankInfosT) -> RankInfosT;
                    _ -> []
                end,
    sys_conn:pack_send(ConnPid, 29001, {TeamRoles}).

%% @doc 邀请玩家
-spec invite(#role{}, binary()) -> ok | {false, binary()}.
invite(#role{id = RoleId}, RoleId) -> {false, ?T("不能跟自己组队")};
invite(Role = #role{id = RoleId}, TarRoleId = {_, TarSid}) ->
    case check_can_invite(Role, TarRoleId) of
        {true, _MainId} ->
            case cluster_lib:cast(TarSid, ?MODULE, invite_handle, [TarRoleId, RoleId]) of
                {error, _} ->
                    {false, ?T("网络繁忙")};
                _ ->
                    holiday_arena_team_db:update_join_list(RoleId, {add, TarRoleId}),
                    NewRole = save_log(Role, 3, #{}),
                    {ok, NewRole}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
invite_handle(RoleId, TarRoleId) ->
    ets:insert(holiday_arena_team_invite, {RoleId, TarRoleId}),
    role_lib:cast(by_id, RoleId, {role, redirect, [29003, {}]}).
check_can_invite(Role = #role{id = RoleId}, TarRoleId = {_, TarSid}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId1 = holiday_arena_team_db:get_main_id(RoleId, Period),
            MainId2 = holiday_arena_team_db:get_main_id(TarRoleId, Period),
            case MainId1 == MainId2 of
                true ->
                    LimitLev = holiday_arena_team_data:get_const(team_open_lev),
                    case role_robot:get_role(TarRoleId) of
                        {ok, #role_robot{lev = Lev}} when Lev >= LimitLev ->
                            case holiday_arena_team_db:has_team(RoleId) of
                                false ->
                                    case catch cluster_lib:call(TarSid, holiday_arena_team_db, has_team, [TarRoleId]) of
                                        false ->
                                            {true, MainId1};
                                        _ ->
                                            {false, ?T("该玩家已有队友")}
                                    end;
                                _ ->
                                    {false, ?T("自己已有队伍")}
                            end;
                        _ ->
                            {false, util:fbin(?T("该玩家等级不足~w级"), [LimitLev])}
                    end;
                _ ->
                    {false, ?T("不能与不同赛区的玩家组成队伍")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 回应入队邀请
-spec apply_invite(#role{}, binary(), 0|1) -> ok | {false, binary()}.
apply_invite(#role{id = RoleId}, RoleId, _) ->
    sys_conn:pack_send(29004, {?false, ?T("不能跟自己组队")}),
    ok;
apply_invite(Role = #role{id = RoleId}, TarRoleId = {_, TarSid}, ?true) ->
    cluster_lib:cast(TarSid, holiday_arena_team_db, update_join_list, [TarRoleId, {del, RoleId}]),
    case check_can_invite(Role, TarRoleId) of
        {true, MainId} ->
            cluster_lib:cast(MainId, holiday_arena_team_mgr, info, [{apply_invite, RoleId, TarRoleId}]),
            ok;
        {false, Msg} ->
            sys_conn:pack_send(29004, {?false, Msg}),
            {false, Msg}
    end;
apply_invite(#role{id = RoleId}, TarRoleId = {_, TarSid}, _) ->
    ets:delete_object(holiday_arena_team_invite, {RoleId, TarRoleId}),
    cluster_lib:cast(TarSid, holiday_arena_team_db, update_join_list, [TarRoleId, {del, RoleId}]),
    sys_conn:pack_send(29004, {?true, <<>>}),
    ok.

%% @doc 回应入队邀请回调
-spec handle_apply_invite(#role{}, true | {false, binary()}) -> ok | {false, binary()}.
handle_apply_invite(Role, {tar_true, _}) ->    %% 别人同意了我的邀请
    clear_invite(Role),
    holiday_arena_team_mgr:sync_role(Role, online),
    {ok, NRole} = push_base(Role),
    {ok, NRole};
handle_apply_invite(Role, {true, _TarRoleId}) -> %% 我同意入队
    clear_invite(Role),
    holiday_arena_team_mgr:sync_role(Role, online),
    sys_conn:pack_send(29004, {?true, ?T("已加入队伍")}),
    Role2 = save_log(Role, 4, #{}),
    {ok, NRole} = push_base(Role2),
    {ok, NRole};
handle_apply_invite(_, {false, Msg}) ->
    sys_conn:pack_send(29004, {?false, Msg}),
    ok.

%% @doc 获取邀请列表
-spec get_invite(#role{}) -> list().
get_invite(Role = #role{id = RoleId}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            L = ets:lookup(holiday_arena_team_invite, RoleId),
            IdsT = [IdT || {_, IdT} <- L],
            {Ids, _} = list_util:split(40, IdsT),
            ConnPid = get('@conn_pid'),
            erlang:spawn(fun() -> do_get_invite(ConnPid, MainId, Ids) end);
%%            TeamRoles = case catch cluster_lib:call(MainId, holiday_arena_team_db, get_role_list, [Ids]) of
%%                            RankInfosT when is_list(RankInfosT) -> RankInfosT;
%%                            _ -> []
%%                        end,
%%            TeamRoles;
        _ ->
            sys_conn:pack_send(29003, {[]})
    end.
do_get_invite(ConnPid, MainId, Ids) ->
    TeamRoles = case catch cluster_lib:call(MainId, holiday_arena_team_db, get_role_list, [Ids]) of
                    RankInfosT when is_list(RankInfosT) -> RankInfosT;
                    _ -> []
                end,

    sys_conn:pack_send(ConnPid, 29003, {TeamRoles}).

%% @doc 获取推荐玩家
-spec get_recommend_list(#role{}) -> list().
get_recommend_list(Role = #role{id = RoleId, max_power = MaxPower, pid = RolePid, m_friend = #m_friend{list = List}}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            case role_misc:check_cd(rpc_29008, 3000) of
                true ->
                    MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                    cluster_lib:cast(MainId, ?MODULE, do_get_recommend_list, [RoleId, RolePid, MaxPower]),
                    [];
                _ ->
%%                    notice:alert(?T("操作过于频繁")),
                    sys_conn:pack_send(29008, {util:get(rpc_29008_data, [])})
            end;
        _ ->
            notice:alert(?T("活动未开启")),
            sys_conn:pack_send(29008, {[]})
    end.
%% 中央服计算推荐玩家
do_get_recommend_list(RoleId, RolePid, MaxPower) ->
    MatchInfoT = holiday_arena_team_data:get_const(team_recommend_player),
    MatchInfo = [{util:floor(MaxPower * MinPowerRio), util:floor(MaxPower * MaxPowerRio)} || {MinPowerRio, MaxPowerRio} <- MatchInfoT],
    Ids = do_get_recommend_list2(MatchInfo, RoleId, []),
    TeamRoles = holiday_arena_team_db:get_role_list(Ids),
    role_lib:cast(by_pid, RolePid, {?MODULE, apply_get_recommend_list, [TeamRoles]}).
do_get_recommend_list2([], _RoleId, MatchList) -> MatchList;
do_get_recommend_list2([{MinPower, MaxPower} | MatchInfo], RoleId, MatchList) ->
    Fun = ets:fun2ms(fun(#holiday_arena_team_role{id = IdT, power = PowerT})
        when  MinPower =< PowerT
        andalso MaxPower >= PowerT
        andalso IdT =/= RoleId
        -> IdT end),
    case ets:select(holiday_arena_team_role, Fun, 60) of
        {MatchL = [_ | _], _} ->
            NewMatchList = MatchList ++ [IdT || IdT <- MatchL, (not lists:member(IdT, MatchList)) andalso (not ets:member(holiday_arena_role_team, IdT))],
            case length(NewMatchList) >= 30 of
                true ->
                    {Ids, _} = list_util:split(20, list_util:shuffle(NewMatchList)),
                    Ids;
                _ ->
                    do_get_recommend_list2(MatchInfo, RoleId, NewMatchList)
            end;
        _ ->
            do_get_recommend_list2(MatchInfo, RoleId, MatchList)
    end.
%% @doc 推荐玩家回调角色进程
apply_get_recommend_list(Role, TeamRoles) ->
    put(rpc_29008_data, TeamRoles),
    sys_conn:pack_send(29008, {TeamRoles}),
    {ok, Role}.

%% @doc 获取邀请列表
-spec get_friend_list(#role{}) -> list().
get_friend_list(Role = #role{pid = RolePid, id = RoleId, m_friend = #m_friend{list = List}}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            case role_misc:check_cd(rpc_29009, 10000) of
                true ->
                    MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                    Ids = [Fid ||  #friend_tmp{fid = Fid} <- List],
                    erlang:spawn(fun() -> do_get_friend_list(RolePid, MainId, Ids, Period) end);
                _ ->
                    sys_conn:pack_send(29009, {util:get(rpc_29009_data, [])})
            end;
        _ ->
            notice:alert(?T("活动未开启")),
            sys_conn:pack_send(29009, {[]})
    end.
do_get_friend_list(RolePid, MainId, IdsT, Period) ->
    Ids = [IdT || IdT <- IdsT, holiday_arena_team_db:get_main_id(IdT, Period) == MainId],
    TeamRoles = case catch cluster_lib:call(MainId, holiday_arena_team_db, get_role_list, [Ids]) of
                    RankInfosT when is_list(RankInfosT) -> RankInfosT;
                    _ -> []
                end,
    role_lib:cast(by_pid, RolePid, {?MODULE, apply_do_get_friend_list, [TeamRoles]}).
%% @doc 推荐玩家回调角色进程
apply_do_get_friend_list(Role, TeamRoles) ->
    put(rpc_29009_data, TeamRoles),
    sys_conn:pack_send(29009, {TeamRoles}),
    {ok, Role}.

%% @doc 一键清除邀请列表
-spec clear_invite(#role{}) -> ok.
clear_invite(#role{id = RoleId}) ->
    L = ets:lookup(holiday_arena_team_invite, RoleId),
    [cluster_lib:cast(TarSid, holiday_arena_team_db, update_join_list, [TarRoleId, {del, RoleId}]) || {_, TarRoleId = {_, TarSid}}<- L],
    ets:delete(holiday_arena_team_invite, RoleId),
    ok.

%% @doc 获取已申请列表
-spec invite_join_list(#role{}) -> ok.
invite_join_list(#role{id = RoleId}) ->
    L = holiday_arena_team_db:get_join_list(RoleId),
    L.

%% @doc 退出队伍
-spec quit_team(#role{}) -> ok | {false, binary()}.
quit_team(Role = #role{id = RoleId, pid = RolePid}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            case cluster_lib:cast(MainId, holiday_arena_team_mgr, info, [{quit_team, RoleId, get('@conn_pid'), RolePid}]) of
                {error, _} -> {false, ?T("网络繁忙")};
                _ -> ok
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 移交队长
-spec team_change_leader(#role{}, role_id()) -> ok | {false, binary()}.
team_change_leader(Role = #role{id = RoleId, pid = RolePid}, TarRoleId) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            case cluster_lib:cast(MainId, holiday_arena_team_mgr, info, [{team_change_leader, RoleId, TarRoleId, get('@conn_pid'), RolePid}]) of
                {error, _} -> {false, ?T("网络繁忙")};
                _ -> ok
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.

%% @doc 积分变动 计算新的最大积分和段位
-spec set_max_score(role_id(), integer(), integer()) -> ok | {false, binary()}.
set_max_score(RoleId, NewScore, ScoreLev) ->
    {OldScore, Oldlev} = var:get_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {1000, 1}),
    var:set_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {max(NewScore, OldScore), max(ScoreLev, Oldlev)}),
    role_lib:cast(by_id, RoleId, {holiday_arena_team_lib, calc_lev_award, []}),
    ok.

%% @doc 积分变动 计算新的最大积分和段位
-spec calc_lev_award(#role{}) -> {ok, #role{}}.
calc_lev_award(Role = #role{id = RoleId, m_holiday_arena_team = M = #m_holiday_arena_team{award_lists = AwardLists}}) ->
    {_OldScore, Oldlev} = var:get_role_var(RoleId, other, ?var_role_var_holiday_arena_team_best_score, {1000, 1}),
    NewAwardList = [{AwardId, util:if_true(AwardState == 0 andalso Oldlev >= AwardId, 1, AwardState)} || {AwardId, AwardState} <- AwardLists],
    NewM = M#m_holiday_arena_team{award_lists = NewAwardList},
    NRole = Role#role{m_holiday_arena_team = NewM},
    {ok, NewRole} = push_base(NRole),
    {ok, NewRole}.

%% @doc 快速匹配
-spec match(#role{}) -> ok | {false, binary()}.
match(Role = #role{id = RoleId = {Rid, _}, name = Name, max_power = MaxPower, pid = RolePid,
    m_holiday_arena_team = #m_holiday_arena_team{ref_count = RefCount, atk_defens = AtkDefens, def_defens = DefDefens, is_enter = IsEnter, end_time = EndTime}}) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            case combat_lib:combat_pid(Role, ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM) of
                {_CombatType, _CombatPid} ->
                    sys_conn:pack_send(29016, {?false, ?T("已在战斗中"), [], [], 0, 0, 0});
                _ ->
                    Data = date:unixtime(),
                    case Data > EndTime of
                        true ->
                            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                            case ets:lookup(holiday_arena_role_team, RoleId) of
                                [#holiday_arena_team_team{is_leader = ?false} | _] ->
                                    sys_conn:pack_send(29016, {?false, ?T("只有队长才能发起挑战"), [], [], 0, 0, 0});
                                [#holiday_arena_team_team{team_role_id = TeamRoleId} | _] ->
                                    case check_count([{RoleId, Name}, {TeamRoleId, false}]) of
                                        true ->
                                            put(holiday_arena_team_role_id, holiday_arena_team_db:has_team(RoleId)),
                                            holiday_arena_team_match_mgr:info(Rid, {RolePid, RoleId, MaxPower, MainId, [RoleId], [RoleId]}),
                                            ok;
                                        {false, Msg} ->
                                            sys_conn:pack_send(29016, {?false, Msg, [], [], 0, 0, 0})
                                    end;
                                _ ->
                                    case check_count([{RoleId, Name}]) of
                                        true ->
                                            put(holiday_arena_team_role_id, holiday_arena_team_db:has_team(RoleId)),
                                            holiday_arena_team_match_mgr:info(Rid, {RolePid, RoleId, MaxPower, MainId, [RoleId], [RoleId]}),
                                            ok;
                                        {false, Msg} ->
                                            sys_conn:pack_send(29016, {?false, Msg, [], [], 0, 0, 0})
                                    end
                            end;
                        _ ->
                            sys_conn:pack_send(29016, {?true, <<>>, AtkDefens, DefDefens, RefCount, EndTime, IsEnter})
                    end
            end;
        _ ->
            sys_conn:pack_send(29016, {?false, ?T("活动未开启"), [], [], 0, 0, 0})
    end.
check_count([]) -> true;
check_count([{Id, Name} | RoleIds]) ->
    case check_count(Id, Name) of
        {false, Msg} -> {false, Msg};
        _ -> check_count(RoleIds)
    end.
check_count(RoleId = {_, Sid}, NameT) ->
    case catch cluster_lib:call(Sid, var, get_role_var, [RoleId, day, ?var_role_day_var_holiday_arena_team_count, holiday_arena_team_data:get_const(team_battle_free)]) of
        Count when is_integer(Count) ->
            case Count =< 0 of
                true ->
                    Name = case NameT == false of
                               true ->
                                   case role_robot:get_role(RoleId) of
                                       {ok, #role_robot{name = TarName}} -> TarName;
                                       _ -> ?T("队友")
                                   end;
                               _ -> NameT
                           end,
                    {false, util:fbin(?T("~ts 挑战次数不足"), [Name])};
                _ -> true
            end;
        _ -> {false, ?T("网络繁忙")}
    end.
do_del_count(RoleId) ->
    case util:get(holiday_arena_team_role_id, false) of
        TeamRoleId = {_, _} ->
            role_lib:cast(by_id, TeamRoleId, {?MODULE, apply_del_count, []}),
            do_del_count2([RoleId, TeamRoleId]);
        _ ->
            do_del_count2([RoleId])
    end.
do_del_count2([]) -> ok;
do_del_count2([RoleId = {_, Sid} | Other]) ->
    cluster_lib:cast(Sid, ?MODULE, del_count, [RoleId]),
    do_del_count2(Other).

%% @doc 扣除挑战次数
-spec apply_del_count(#role{}) -> ok.
apply_del_count(Role) ->
    holiday_arena_team_mgr:sync_role(Role, online),
    notice:alert(?T("队长已在协力段位赛发起战斗，稍后可查看战报")),
    ok.

%% @doc 扣除挑战次数
-spec del_count(role_id()) -> ok.
del_count(RoleId) ->
    CombatCount = var:get_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, holiday_arena_team_data:get_const(team_battle_free)),
    case CombatCount > 0 of
        true -> skip;
        _ -> ?ERR("角色id:~w玩家在扣除次数时，挑战次数异常:~w", [RoleId, CombatCount])
    end,
    var:set_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, max(0, CombatCount - 1)),
    ok.

%% @doc 购买挑战次数
-spec buy_count(role_id()) -> ok.
buy_count(Role = #role{id = RoleId}) ->
    CombatCount = var:get_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, holiday_arena_team_data:get_const(team_battle_free)),
    BuyCount = var:get_var(Role, day, ?var_day_holiday_arena_team_buy_count, 0),
    case holiday_arena_team_data:get_buy_count_expend(BuyCount + 1) of
        Expend = [_ | _] ->
            GL = format:val_to_loss(Expend, buy_count),
            case role_gain:do(Role, GL) of
                {ok, NRole} ->
                    log:log_gain(GL, Role, NRole, ?LS("活动组队竞技场购买次数"), util:fbin("当前次数:~w, 当前已购买次数:~w", [CombatCount, BuyCount])),
                    var:set_role_var(RoleId, day, ?var_role_day_var_holiday_arena_team_count, CombatCount + 1),
                    NewRole = var:set_var(NRole, day, ?var_day_holiday_arena_team_buy_count, BuyCount + 1),
                    {ok, NewRole, CombatCount + 1, BuyCount + 1};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    {false, ?T("购买次数失败")}
            end;
        _ ->
            {false, ?T("今日可购买次数已用完")}
    end.

%% @doc 快速匹配
-spec ref_match(#role{}) -> ok | {false, binary()}.
ref_match(Role = #role{id = RoleId = {Rid, _}, max_power = MaxPower, pid = RolePid,
    m_holiday_arena_team = #m_holiday_arena_team{ref_count = RefCount, atk_defens = AtkDefens, def_defens = DefDefens, is_enter = IsEnter, end_time = EndTime}}) ->
    case is_open(Role) of
        {true, Period, _EndTime} when DefDefens =/= [] ->
            case ets:lookup(holiday_arena_role_team, RoleId) of
                [#holiday_arena_team_team{is_leader = ?false} | _] ->
                    sys_conn:pack_send(29017, {?false, ?T("只有队长刷新对手")}),
                    {ok, Role};
                _ ->
                    Data = date:unixtime(),
                    case Data > EndTime of
                        false ->
                            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                            Ids1 = [IdT || #holiday_arena_team_defense_role{id = IdT} <- AtkDefens],
                            Ids2 = [IdT || #holiday_arena_team_defense_role{id = IdT} <- DefDefens],
%%                            role:unset_timer(holiday_arena_team_to_combat_timer),
                            put(holiday_arena_team_role_id, holiday_arena_team_db:has_team(RoleId)),
                            holiday_arena_team_match_mgr:info(Rid, {ref_match, RolePid, RoleId, MaxPower, MainId, [RoleId | Ids1], [RoleId | Ids2]}),
                            NewRole = role_timer:del(holiday_arena_team_to_combat_timer, Role),
                            {ok, NewRole};
                        _ when RefCount > 3 ->
                            sys_conn:pack_send(29017, {?false, ?T("刷新次数已用完")}),
                            {ok, Role};
                        _ ->
                            sys_conn:pack_send(29017, {?false, ?T("当前对手已过期, 重新打开界面自动刷新")}),
                            {ok, Role}
                    end
            end;
        {true, _Period, _EndTime} ->
            sys_conn:pack_send(29017, {?false, ?T("当前未匹配对手")}),
            {ok, Role};
        _ ->
            sys_conn:pack_send(29017, {?false, ?T("活动未开启")}),
            {ok, Role}
    end.
%% @doc 快速匹配
-spec match_over(#role{}, term()) -> ok | {false, binary()}.
match_over(Role = #role{id = RoleId, m_holiday_arena_team = M}, {true, AtkDefens, DefDefens}) ->
%%    EndTime = date:unixtime() + ?minu_s,
    case is_open(Role) of
        {true, Period, _} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            AfterTime = holiday_arena_team_data:get_const(team_opponent_time),
            EndTime = date:unixtime() + AfterTime,
            NewAtkDefens = calc_robot_data(Role, AtkDefens, []),
            NewDefDefens = calc_robot_data(Role, DefDefens, []),
            NewRole = Role#role{m_holiday_arena_team = M#m_holiday_arena_team{atk_defens = NewAtkDefens, ref_count = 0, def_defens = NewDefDefens, end_time = EndTime}},
            sys_conn:pack_send(29016, {?true, <<>>, NewAtkDefens, NewDefDefens, 0, EndTime, 0}),
            big_world_lib:cast(MainId, holiday_arena_team_mgr, info, [{match_lock, RoleId, ?hour_s}]),
%%            role:set_ms_timer(holiday_arena_team_to_combat_timer, AfterTime * 1000, {?MODULE, auto_combat, []}),
            Timer1 = #timer{id = holiday_arena_team_to_combat_timer, timeout = max(1, AfterTime) * 1000, times = 1, m = ?MODULE, f = auto_combat, a = []},
            NewRole2 = role_timer:add(Timer1, NewRole),
            {ok, NewRole2};
        _ ->
            {ok, Role}
    end;
match_over(Role = #role{m_holiday_arena_team = M = #m_holiday_arena_team{ref_count = RefCount}}, {true, ref_match, AtkDefens, DefDefens}) ->
%%    EndTime = date:unixtime() + ?minu_s,
    AfterTime = holiday_arena_team_data:get_const(team_opponent_time),
    EndTime = date:unixtime() + AfterTime,
    NewAtkDefens = calc_robot_data(Role, AtkDefens, []),
    NewDefDefens = calc_robot_data(Role, DefDefens, []),
    NewRole = Role#role{m_holiday_arena_team = M#m_holiday_arena_team{atk_defens = NewAtkDefens, ref_count = RefCount + 1, def_defens = NewDefDefens, end_time = EndTime}},
    sys_conn:pack_send(29016, {?true, <<>>, NewAtkDefens, NewDefDefens, RefCount + 1, EndTime, 0}),

%%    role:set_ms_timer(holiday_arena_team_to_combat_timer, AfterTime * 1000, {?MODULE, auto_combat, []}),
    Timer1 = #timer{id = holiday_arena_team_to_combat_timer, timeout = max(1, AfterTime) * 1000, times = 1, m = ?MODULE, f = auto_combat, a = []},
    NewRole2 = role_timer:add(Timer1, NewRole),

    sys_conn:pack_send(29017, {?true, <<>>}),
    {ok, NewRole2};
match_over(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{end_time = EndTime}}, {false, ref_match, Msg}) ->
    sys_conn:pack_send(29017, {?false, Msg}),
%%    role:set_ms_timer(holiday_arena_team_to_combat_timer, max(1, EndTime - date:unixtime()) * 1000, {?MODULE, auto_combat, []}),
    Timer1 = #timer{id = holiday_arena_team_to_combat_timer, timeout = max(1, EndTime - date:unixtime()) * 1000, times = 1, m = ?MODULE, f = auto_combat, a = []},
    NewRole2 = role_timer:add(Timer1, Role),
    {ok, NewRole2};
match_over(Role, {false, Msg}) ->
    sys_conn:pack_send(29016, {?false, Msg, [], [], 0, 0, 0}),
    {ok, Role}.
calc_robot_data(_Role, [], L) -> L;
calc_robot_data(Role, [Data = #holiday_arena_team_defense_role{id = {_, <<"robot">>}} | Defens], L) ->
    Data2 = calc_robot_data(Role, Data),
    calc_robot_data(Role, Defens, [Data2 | L]);
calc_robot_data(Role, [Data = #holiday_arena_team_defense_role{id = Id} | Defens], L) ->
    calc_robot_data(Role, Defens, [Data | L]).
calc_robot_data(Role, Data = #holiday_arena_team_defense_role{id = Id = {Rid, _}}) ->
    RobotId = Rid div 100,
    #{partners := PL, lev := Lev, face := Face, formation := FormationType, sprite_info := {SpriteLev, SpriteBreakLev, Sprites}, hallows := {HallowsId, HallowsStep, HallowsSkill}} = robot:get(Role, RobotId, #{max_num => 5}),
    PosInfo = [#holiday_arena_team_partners_info{attr = Attr, dower_skill = DowerSkill, set_skill = SetSkill, id = PId, pos = PId, bid = Bid, lev = PLev,  break_lev = BreakLev, star = Star, power = Power, use_skin = SkinId, resonate_lev = ResonateLev}
        || #partner{id = PId, bid = Bid, use_skin = SkinId, lev = PLev, dower_skill = DowerSkill, set_skills = SetSkill, break_lev = BreakLev, all_attr = Attr, star = Star, power = Power, resonate_lev = ResonateLev} <- PL],
    AllPower = lists:sum([PowerT || #holiday_arena_team_partners_info{power = PowerT} <- PosInfo]),
    NamePrefix = util:rand_list(random_name_data:arena_list(1)),
    NameMiddle = util:rand_list(random_name_data:arena_list(2)),
    NameSuffix = util:rand_list(random_name_data:arena_list(3)),
    Name = <<NamePrefix/binary, NameMiddle/binary, NameSuffix/binary>>,
    SpriteAttr = sprite_tree:calc_attr_by_lev(SpriteLev, SpriteBreakLev),
    Data#holiday_arena_team_defense_role{
        name = Name
        ,face_id = Face
        ,lev = min(?max_lev, Lev)
        ,power = AllPower
        ,formation_type = FormationType
        ,hallows_id = HallowsId
        ,hallows_lev = HallowsStep
        ,hallows_skill_lev = HallowsSkill
        ,partner_infos = PosInfo

        ,sprite_lev = SpriteLev
        ,sprite_breka_lev = SpriteBreakLev
        ,sprite_attr = SpriteAttr
        ,sprites = Sprites
    }.

%% @doc 匹配对手确认
-spec match_confirm(#role{}) -> ok | {false, binary()}.
match_confirm(Role = #role{m_holiday_arena_team = M = #m_holiday_arena_team{def_defens = [_ |_ ]}}) ->
    NewRole = Role#role{m_holiday_arena_team = M#m_holiday_arena_team{is_enter = ?true}},
    {ok, NewRole};
match_confirm(Role) ->
    {ok, Role}.

%% @doc 缓存出站顺序
-spec combat_pos_info_cache(#role{}, list()) -> #role{}.
combat_pos_info_cache(Role = #role{m_holiday_arena_team = M = #m_holiday_arena_team{atk_defens = AtkDefens}}, PosInfo) ->
    Flag = lists:sort([IdT || #holiday_arena_team_defense_role{id = IdT} <- AtkDefens]) == lists:sort([IdT || {IdT, _} <- PosInfo]),
    Flag2 = lists:seq(1, 3) == lists:sort([PosT || {_, PosT} <- PosInfo]),
    case Flag == false orelse Flag2 == false of
        true ->
            Role;
        _ ->
            Fun = fun(Data = #holiday_arena_team_defense_role{id = IdT}, Acc) ->
                case lists:keyfind(IdT, 1, PosInfo) of
                    {IdT, PosT} ->
                        [Data#holiday_arena_team_defense_role{pos = PosT} | Acc];
                    _ ->
                        [Data | Acc]
                end
                  end,
            NAtkDefens = lists:foldl(Fun, [], AtkDefens),
            NewM = M#m_holiday_arena_team{atk_defens = NAtkDefens},
            Role#role{m_holiday_arena_team = NewM}
    end.

%% @doc 自动战斗
-spec auto_combat(#role{}) -> {ok, #role{}}.
auto_combat(Role) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM) of
        {_CombatType, _CombatPid} ->
%%            notice:alert(?T("已在战斗中")),
            ok;
        false ->
            case combat(Role) of
                {false, Msg} ->
                    notice:alert(Msg),
                    ok;
                {ok, NRole} ->
%%                    role:unset_timer(holiday_arena_team_to_combat_timer),
                    NewRole = role_timer:del(holiday_arena_team_to_combat_timer, NRole),
                    {ok, NewRole}
            end;
        _ -> ok
    end.

combat(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{atk_defens = AtkDefens, def_defens = DefDefens}}) when AtkDefens == [] orelse DefDefens == [] ->
    {ok, Role};
combat(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{atk_defens = AtkDefens, def_defens = DefDefens}}) ->
    case check_can_combat(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            Round = 1,
%%            put(holiday_arena_team_combat_atk_info, [to_log_face(Data) || Data <- AtkDefens]),
%%            put(holiday_arena_team_combat_def_info, [to_log_face(Data) || Data <- DefDefens]),
            do_combat(Role, Round, AtkDefens, DefDefens, new_combat)
    end.
to_log_face(Data) ->
    #holiday_arena_team_log_face{
        id = Data#holiday_arena_team_defense_role.id
        ,pos = Data#holiday_arena_team_defense_role.pos
        ,is_leader = Data#holiday_arena_team_defense_role.is_leader
        ,lev = Data#holiday_arena_team_defense_role.lev
        ,name = Data#holiday_arena_team_defense_role.name
        ,face_id = Data#holiday_arena_team_defense_role.face_id
        ,avatar_bid = Data#holiday_arena_team_defense_role.avatar_bid
        ,face_file = Data#holiday_arena_team_defense_role.face_file
        ,face_update_time = Data#holiday_arena_team_defense_role.face_update_time
    }.
%% @doc 挑战对手
-spec combat(#role{}, list()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{m_holiday_arena_team = M = #m_holiday_arena_team{atk_defens = AtkDefens, def_defens = DefDefens}}, PosInfo) ->
    Flag = lists:sort([IdT || #holiday_arena_team_defense_role{id = IdT} <- AtkDefens]) == lists:sort([IdT || {IdT, _} <- PosInfo]),
    Flag2 = lists:seq(1, 3) == lists:sort([PosT || {_, PosT} <- PosInfo]),
    case check_can_combat(Role) of
        {false, Msg} ->
            {false, Msg};
        _ when Flag == false orelse Flag2 == false ->
            {false, ?T("参数错误")};
        _ ->
            case combat_lib:combat_pid(Role, ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM) of
                {_CombatType, _CombatPid} ->
                    {false, ?T("已在战斗中")};
                _ ->
                    Round = 1,
                    Fun = fun(Data = #holiday_arena_team_defense_role{id = IdT}, Acc) ->
                        case lists:keyfind(IdT, 1, PosInfo) of
                            {IdT, PosT} ->
                                [Data#holiday_arena_team_defense_role{pos = PosT} | Acc];
                            _ ->
                                [Data | Acc]
                        end
                          end,
                    NAtkDefens = lists:foldl(Fun, [], AtkDefens),
                    NewM = M#m_holiday_arena_team{atk_defens = NAtkDefens},
%%            put(holiday_arena_team_combat_atk_info, [to_log_face(Data) || Data <- NAtkDefens]),
%%            put(holiday_arena_team_combat_def_info, [to_log_face(Data) || Data <- DefDefens]),
                    do_combat(Role#role{m_holiday_arena_team = NewM}, Round, NAtkDefens, DefDefens, new_combat)
            end
    end.
check_can_combat(Role) ->
    case is_open(Role) of
        {true, _Period, _EndTime} -> true;
        _ ->
            {false, ?T("活动未开启")}
    end.
do_combat(Role, Round, AtkDefens, DefDefens, _Result) when Round > 3 ->
    ?DEBUG("do_combat==~ts====~w", [Role#role.name, Round]),
    do_combat_over(Role, AtkDefens, DefDefens);
do_combat(RoleT = #role{id = RoleId, combat_type_list = CombatTypeList}, Round, AtkDefens, DefDefens, Result) ->
    CombatType = ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM,
    Role = util:if_true(Round == 1, RoleT, RoleT#role{combat_pid = 0, combat_type_list = lists:keydelete(CombatType, 1, CombatTypeList)}),
    {FormationType, AtkList, APartnerObjs} = get_fight_object(Role, Round, AtkDefens),
    {BFormationType, DefList, BPartnerObjs} = get_fight_object(Role, Round, DefDefens),
    {WinCount, LoseCount} = util:get(holiday_arena_team_win_count, {0, 0}),
    {Result1, Result2, Result3} = util:get(holiday_arena_team_combat_result, {0, 0, 0}),
    if
        APartnerObjs == [], BPartnerObjs == [] ->
            if
                Round == 1 -> put(holiday_arena_team_combat_result, {?COMBAT_RESULT_DRAW, Result2, Result3});
                Round == 2 -> put(holiday_arena_team_combat_result, {Result1, ?COMBAT_RESULT_DRAW, Result3});
                true -> put(holiday_arena_team_combat_result, {Result1, Result2, ?COMBAT_RESULT_DRAW})
            end,
            do_combat(Role, Round + 1, AtkDefens, DefDefens, Result);
        APartnerObjs == [] -> %% 进攻方没有下一场战斗的数据 则本轮输
            if
                Round == 1 -> put(holiday_arena_team_combat_result, {?COMBAT_RESULT_LOSE, Result2, Result3});
                Round == 2 -> put(holiday_arena_team_combat_result, {Result1, ?COMBAT_RESULT_LOSE, Result3});
                true -> put(holiday_arena_team_combat_result, {Result1, Result2, ?COMBAT_RESULT_LOSE})
            end,
            put(holiday_arena_team_win_count, {WinCount, LoseCount + 1}),
            do_combat(Role, Round + 1, AtkDefens, DefDefens, Result);
        BPartnerObjs == [] -> %% 防守方没有下一场战斗的数据 则本轮赢
            if
                Round == 1 -> put(holiday_arena_team_combat_result, {?COMBAT_RESULT_WIN, Result2, Result3});
                Round == 2 -> put(holiday_arena_team_combat_result, {Result1, ?COMBAT_RESULT_WIN, Result3});
                true -> put(holiday_arena_team_combat_result, {Result1, Result2, ?COMBAT_RESULT_WIN})
            end,
            put(holiday_arena_team_win_count, {WinCount + 1, LoseCount}),
            do_combat(Role, Round + 1, AtkDefens, DefDefens, Result);
        true ->
            %% 客户端字段:能否跳过1队战斗 (0不能  1:能)
            TarName = case lists:keyfind(Round, #holiday_arena_team_defense_role.pos, DefDefens) of
                          #holiday_arena_team_defense_role{name = NameT} -> NameT;
                          _ -> <<>>
                      end,
            {AName, AScoreLev} = case lists:keyfind(Round, #holiday_arena_team_defense_role.pos, AtkDefens) of
                        #holiday_arena_team_defense_role{name = NameT2, score_lev = ScoreLevT} -> {NameT2, ScoreLevT};
                        _ -> {<<>>, 1}
                    end,
            {ok, CRole0} = role_convert:do(combat_role, Role),
            CRole = CRole0#combat_role{name = AName, conn_pid = 0, group = ?COMBAT_GROUP_A, is_auto = true, is_offline = true, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false},
            Args = #{
                on_role_combat_end => {?MODULE, do_next_combat, [{Round, AtkDefens, DefDefens}]}
%%                ,ext_args => [{cli_ext_args, [Flag]}, {is_show_panel, false}]
                ,ext_args => [{cli_ext_args, [Round, Result1, Result2, Result3]}, {is_show_panel, false}]
                ,formation => [{?COMBAT_GROUP_A, FormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                ,target_role_name => TarName, combat_role => CRole
            },
            put('is_multiple_combat', ?true),
            case combat_lib:start_combat(Role, CombatType, AtkList, [DefList], Args) of
                {ok, _CombatPid} ->
                    ?DEBUG("do_combat==~ts====~w ~w ~w", [Role#role.name, Round, CombatType, Role#role.combat_type_list]),
%%                    role:unset_timer(holiday_arena_team_to_combat_timer),
                    NewRole =
                    case Result == new_combat of
                        true ->
                            put(holiday_arena_team_combat_atk_info, [to_log_face(Data) || Data <- AtkDefens]),
                            put(holiday_arena_team_combat_def_info, [to_log_face(Data) || Data <- DefDefens]),
                            holiday_arena_team_mgr:sync_role(Role, online),
                            do_del_count(RoleId),
                            log:save(task, {Role, 0, AScoreLev, util:fbin(?T("段位~w"), [AScoreLev]), 91, ?LS("组队竞技胜率"), ?LS("战斗开始")}),
                            case util:get(holiday_arena_team_role_id, false) of
                                {TeamRid, TeamSid} ->
                                    NewRoleT = save_log(Role, 2, #{team_role_id => {TeamRid, TeamSid}}),
                                    log:save(join, {Role, ?LS("新版组队"), ?LS("队长挑战"), 1, 0, util:fbin(?LS("队友id:~w_~ts"), [TeamRid, TeamSid])}),
                                    NewRoleT;
                                _ ->
                                    NewRoleT = save_log(Role, 2, #{}),
                                    log:save(join, {Role, ?LS("新版组队"), ?LS("队长挑战"), 1, 0, ?LS("队友id:[]")}),
                                    NewRoleT
                            end;
                        _ -> Role
                    end,
                    NewRole2 = role_timer:del(holiday_arena_team_to_combat_timer, NewRole),
                    {ok, NewRole2};
                {false, Err} ->
                    case Result == new_combat of
                        true ->
                            ?ERR("组队竞技场副本进战斗失败:~w", [{RoleId, Round, Err}]),
                            case is_open(Role) of
                                {true, Period, _EndTime} ->
                                    MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
                                    big_world_lib:cast(MainId, holiday_arena_team_mgr, info, [{match_unlock, RoleId}]);
                                _ -> skip
                            end,
                            erase('is_multiple_combat'),
                            {false, Err};
                        _ ->
                            do_combat(Role, Round + 1, AtkDefens, DefDefens, Result)
                    end
            end
    end.
get_fight_object(Role = #role{id = Id, partner_bag = #partner_bag{partner_list = Partners}}, Round, AtkDefens) ->
    case lists:keyfind(Round, #holiday_arena_team_defense_role.pos, AtkDefens) of
        #holiday_arena_team_defense_role{id = Id} -> %% 是自己的话就用实时的阵容
            #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM),
            #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
            Fun = fun(#formation_pos{id = IdT, pos = Pos}) ->
                Partner = lists:keyfind(IdT, #partner.id, Partners),
                FO1 = partner_lib:gen_fight_object(Role, Partner, combat_lib:is_leader(Pos)),
                Pos1 = list_util:keyfind(Pos, FightPos),
                FO1#fight_object{pos = Pos1}
                  end,
            PartnerObj = [Fun(P) || P <- PosInfo],
            AtkGroup = sprite_tree:gen_fight_object_type(Role, ?FORMATION_SYS_TYPE_HOLIDAY_ARENA_TEAM) ++ hallows_lib:gen_fight_object(Role, HallowsId) ++ PartnerObj,
            AtkGroup1 = combat_attr:calc(AtkGroup, ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM, Role),
            {FormationType, AtkGroup1, PartnerObj};
        DeFenseRole = #holiday_arena_team_defense_role{id = TarRoleId, lev = Rolelev, sprite_lev = SpriteLev, sprite_attr = SpriteAttr, sprites = Sprites, hallows_id = HallowsId, hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, formation_type = FormationType, hallows_refine = HallowsRefine,
            partner_infos = PartnerDefense, hallows_look_id = HallowsLookId, hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_all_look_ids = AllLooksIds} ->
            PartnerObj = [gen_def_fight_objects_(PartnerInfo, FormationType, TarRoleId, Role) || PartnerInfo <- PartnerDefense],
            AtkGroup = sprite_tree:gen_fight_object(Rolelev, SpriteLev, SpriteAttr, Sprites) ++
                hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowsRefine) ++
                PartnerObj,
            AtkGroup1 = combat_attr:calc(AtkGroup, ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM, DeFenseRole),
                {FormationType, AtkGroup1, PartnerObj};
        _ ->
            {1, [], []}
    end.

gen_def_fight_objects_(#holiday_arena_team_partners_info{
    pos = Pos
    ,id = Id
    ,bid = Bid
    ,lev = Lev
    ,star = Star
    ,break_lev = BreakLev
    ,dower_skill = DowerSkill
    ,power = Power

    ,attr = Attr
    ,set_skill = SetSkill
    ,use_skin = UseSkin
    ,resonate_lev = ResnateLev
}, FormationType, RoleId, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    P0 = partner:init_partner(Role, BaseData, Id, Lev, Star),
    P = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev, dower_skill = DowerSkill}),
    P1 = P#partner{all_attr = Attr, power = Power, lev = Lev, star = Star, break_lev = BreakLev, set_skills = SetSkill, use_skin = UseSkin,
        resonate_lev = ResnateLev},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

do_combat2(Role) ->
    case erase(holiday_arena_team_do_combat_arge) of
        {Round, AtkDefens, DefDefens, ResultT} ->
            case do_combat(Role, Round, AtkDefens, DefDefens, ResultT) of
                {ok, NRole} ->
                    {ok, NRole};
                {ok, NRole, _} ->
                    {ok, NRole};
                _ERR ->
                    ?ERR("[~ts]进战斗失败~w", [Role#role.name, _ERR]),
                    ok
            end;
        _Err ->
            ?ERR("~ts跨服竞技场进下一场战斗失败~w", [Role#role.name, _Err]),
            ok
    end.

%% @doc 战斗结束
-spec do_next_combat(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
%% @doc 战斗结算处理
do_next_combat(Role = #role{pid = Pid, ui_combat_type = UiCombatType}, CombatResult = #combat_result{hurt_statistics = HurtStatistics, replay_id = ReplayId, result = ResultT}, _Combat,
        {Round, AtkDefens, DefDefens}) ->

    {Result1, Result2, Result3} = util:get(holiday_arena_team_combat_result, {0, 0, 0}),
    if
        Round == 1 -> put(holiday_arena_team_combat_result, {ResultT, Result2, Result3});
        Round == 2 -> put(holiday_arena_team_combat_result, {Result1, ResultT, Result3});
        true -> put(holiday_arena_team_combat_result, {Result1, Result2, ResultT})
    end,

    {OldWinCount, OldLose} = util:get(holiday_arena_team_win_count, {0, 0}),
    {WinCount, Lose} =
    case ResultT == ?COMBAT_RESULT_WIN of
        true ->
            put(holiday_arena_team_win_count, {OldWinCount + 1, OldLose}),
            {OldWinCount + 1, OldLose};
        _ ->
            put(holiday_arena_team_win_count, {OldWinCount, OldLose + 1}),
            {OldWinCount, OldLose + 1}
    end,

    OldRoundLog = util:get(holiday_arena_team_round_log, []),
    RoundLog = #holiday_arena_team_log_info{a_name = AName, b_name = BName} = to_round_log(CombatResult, Round, AtkDefens, DefDefens),
    put(holiday_arena_team_hurt_statistics, [{Round, Round, Round, HurtStatistics, ReplayId, AName, BName, ResultT} | util:get(holiday_arena_team_hurt_statistics, [])]),
    put(holiday_arena_team_round_log, [{Round, RoundLog} | OldRoundLog]),
    case WinCount >= 2 orelse Lose >= 2 of
        true ->
            do_combat_over(Role, AtkDefens, DefDefens);
        _ ->
            case UiCombatType == ?COMBAT_TYPE_HOLIDAY_ARENA_TEAM of
                true ->
                    put(holiday_arena_team_do_combat_arge, {Round + 1, AtkDefens, DefDefens, ResultT}),
                    role:apply(async, Pid, {?MODULE, do_combat2, []}),
                    {ok, Role};
                _ ->
                    do_combat(Role, Round + 1, AtkDefens, DefDefens, ResultT)
            end
    end.

do_combat_over(Role = #role{id = RoleId, pid = RolePid}, AtkDefens, DefDefens) ->
    HurtStatistics = util:get(holiday_arena_team_hurt_statistics, []),
    {WinCount, LoseCount} = util:get(holiday_arena_team_win_count, {0, 0}),
    put(holiday_arena_team_combat_over_statistics, HurtStatistics),
    erase('is_multiple_combat'),
    erase(holiday_arena_team_hurt_statistics),
    erase(holiday_arena_team_win_count),
    erase(holiday_arena_team_combat_result),
    erase(holiday_arena_team_do_combat_arge),
    case is_open(Role) of
        {true, Period, EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            {MyRank, MyScore, MyScoreLev} =
                case lists:keyfind(RoleId, #holiday_arena_team_defense_role.id, AtkDefens) of
                    #holiday_arena_team_defense_role{rank = RankT, score = ScoreT, score_lev = ScoreLevT} -> {RankT, ScoreT, ScoreLevT};
                    _ -> {0, 1000, 1}
                end,
            {TarRank, TarScore, TarScoreLev, TarRoleId} =
                case lists:keyfind(?true, #holiday_arena_team_defense_role.is_leader, DefDefens) of
                    #holiday_arena_team_defense_role{rank = RankT1, score = ScoreT1, score_lev = ScoreLevT1, id = TarRoleIdT} -> {RankT1, ScoreT1, ScoreLevT1, TarRoleIdT};
                    _ -> {0, 1000, 1, {0, <<>>}}
                end,
            ?DEBUG("elite_combat_over=~ts===~w", [Role#role.name, {MyRank, MyScore, MyScoreLev, TarRank, TarScore, TarScoreLev}]),

            Result = util:if_true(WinCount >= LoseCount, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
            ?DEBUG("combat_over=~ts===~w", [Role#role.name, Result]),

            AllPower = lists:sum([Power || #holiday_arena_team_defense_role{power = Power} <- AtkDefens]),
            TeamRoleId = util:get(holiday_arena_team_role_id, false),
            ArgMaps = #{is_win => Result, team_role_id => TeamRoleId, all_power => AllPower, id => RoleId, role_pid => RolePid, tar_role_id => TarRoleId, my_score_info => {MyRank, MyScore, MyScoreLev},  tar_score_info => {TarRank, TarScore, TarScoreLev}, win_count => WinCount, lose_count => LoseCount},
            cluster_lib:cast(MainId, holiday_arena_team_mgr, info, [{combat_over, ArgMaps}]),
            {ok, Role};
        _ ->
            {ok, Role}
    end.

%% @doc 战斗结算回调
apply_do_combat_over(Role = #role{id = RoleId, m_holiday_arena_team = M = #m_holiday_arena_team{atk_defens = AtkDefens, def_defens = DefDefens}}, Maps) ->
    Result = maps:get(is_win, Maps, ?COMBAT_RESULT_WIN),
    WinCount = maps:get(win_count, Maps, 0),
    LoseCount = maps:get(lose_count, Maps, 0),
    TeamRoleId = maps:get(team_role_id, Maps, false),
    TarRoleId = maps:get(tar_role_id, Maps, false),
    {MyRank, MyScore, MyScoreLev} = maps:get(my_score_info, Maps,  {0, 1000, 1}),
    {MyRank2, MyScore2, MyScoreLev2} = maps:get(my_new_score_info, Maps,  {0, 1000, 1}),
    HurtStatistics = util:get(holiday_arena_team_combat_over_statistics, []),
    erase(holiday_arena_team_combat_over_statistics),

    sys_conn:pack_send(29020, {Result, WinCount, LoseCount, MyScoreLev, MyScoreLev2, MyScore, MyScore2, MyRank, MyRank2, HurtStatistics}),

    NewM = M#m_holiday_arena_team{ref_count = 0, atk_defens = [], def_defens = [], end_time = 0, is_enter = 0},
    NewRole = Role#role{m_holiday_arena_team = NewM},

    ReplayList = util:get(holiday_arena_team_round_log, []),
    erase(holiday_arena_team_round_log),

    AtkInfo = util:get(holiday_arena_team_combat_atk_info, []),
    DefInfo = util:get(holiday_arena_team_combat_def_info, []),
    {DefOldRank, DefRank, DefScore, DefOldScore} = maps:get(tar_new_score_info, Maps,  {0, 0, 1000, 1000}),
    {TeamRank, NewTeamRank, TeamRankScore, NewTeamRankScore} = maps:get(team_role_score_info, Maps,  {0, 0, 1000, 1000}),
    Log = to_combat_log(AtkInfo, DefInfo, {MyRank, MyRank2, MyScore, MyScore2}, {DefOldRank, DefRank, DefScore, DefOldScore}, Result, WinCount, LoseCount, ReplayList),
    AtkLog = Log#holiday_arena_team_log{is_atk = ?true},
    DefLog = Log#holiday_arena_team_log{is_atk = ?false},
    cluster_lib:cast(element(2, RoleId), holiday_arena_team_mgr, info, [{add_log, RoleId, AtkLog}]),
    case TeamRoleId of
        {_, SidT} ->
            Log2 = to_combat_log(AtkInfo, DefInfo, {TeamRank, NewTeamRank, TeamRankScore, NewTeamRankScore}, {DefOldRank, DefRank, DefScore, DefOldScore}, Result, WinCount, LoseCount, ReplayList),
            role_lib:cast(by_id, TeamRoleId, {?MODULE, apply_team_combat_over, []}),
            cluster_lib:cast(SidT, holiday_arena_team_mgr, info, [{add_log, TeamRoleId, Log2#holiday_arena_team_log{is_atk = ?true}}]);
        _ ->
            skip
    end,
    case Result of
        ?COMBAT_RESULT_WIN ->
            log:save(task, {Role, 1, MyScoreLev, util:fbin(?T("段位~w"), [MyScoreLev]), 91, ?LS("组队竞技胜率"), ?LS("战斗胜利")});
        _ ->
            log:save(task, {Role, 2, MyScoreLev, util:fbin(?T("段位~w"), [MyScoreLev]), 91, ?LS("组队竞技胜率"), ?LS("战斗失败")})
    end,
    case TarRoleId of
        {_, SidT2} ->
            cluster_lib:cast(SidT2, holiday_arena_team_mgr, info, [{add_log, TarRoleId, DefLog}]);
        _ ->
            skip
    end,
%%    [cluster_lib:cast(SidT, holiday_arena_team_mgr, info, [{add_log, IdT, AtkLog}])|| #holiday_arena_team_log_face{id = IdT = {_, SidT}} <- AtkInfo, SidT =/= <<"robot">>],
%%    [cluster_lib:cast(SidT, holiday_arena_team_mgr, info, [{add_log, IdT, DefLog}])|| #holiday_arena_team_log_face{id = IdT = {_, SidT}} <- DefInfo, SidT =/= <<"robot">>],


    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            big_world_lib:cast(MainId, holiday_arena_team_mgr, info, [{match_unlock, RoleId}]);
        _ -> skip
    end,
    erase('is_multiple_combat'),
    {ok, NewRole}.

%% @doc 扣除挑战次数
-spec apply_team_combat_over(#role{}) -> {ok, #role{}}.
apply_team_combat_over(Role) ->
    notice:alert(?T("您有新的战报，请前往协力段位赛查看")),
    sys_conn:pack_send(29028, {?true}),
    {ok, Role}.

%% @doc 领取段位奖励
-spec get_lev_award(#role{}, pos_integer()) -> ok | {false, binary()}.
get_lev_award(Role = #role{m_holiday_arena_team = #m_holiday_arena_team{award_lists = AwardLists}}, AwardId) ->
    case holiday_arena_team_data:get_lev_award(AwardId) of
        Award = [_ | _] ->
            case is_open(Role) of
                {true, _Period, _EndTime} ->
                    case lists:keyfind(AwardId, 1, AwardLists) of
                        {_, 1} ->
                            GL = format:val_to_gain(Award, get_lev_award),
                            case role_gain:do_notice(Role, GL) of
                                {ok, NRole = #role{m_holiday_arena_team = M = #m_holiday_arena_team{award_lists = OldAwardLists}}} ->
                                    log:log_gain(GL, Role, NRole, ?LS("活动组队竞技场领取段位奖励"), util:fbin("奖励id:~w", [AwardId])),
                                    NewAwardLists = lists:keystore(AwardId, 1, OldAwardLists, {AwardId, 2}),
                                    NewM = M#m_holiday_arena_team{award_lists = NewAwardLists},
                                    {ok, NRole#role{m_holiday_arena_team = NewM}, NewAwardLists};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                _ ->
                                    {false, ?T("领取奖励失败")}
                            end;
                        {_, 2} ->
                            {false, ?T("奖励已领取")};
                        _ ->
                            {false, ?T("奖励不可领取")}
                    end;
                _ ->
                    {false, ?T("活动未开启")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 进入场景
-spec enter(#role{}) -> #role{}.
enter(Role) ->
    NewRole = role_trigger:fire([#evt_enter_holiday_arena_team{}], Role),
    NewRole2 = save_log(NewRole, 1, #{}),
    NewRole2.

save_log(Role, Type, Maps) ->
    List = var:get_var(Role, day, ?var_day_log_holiday_arena_team_enter, []),
    case lists:member(Type, List) of
        true -> Role;
        _ ->
            do_save_log(Role, Type, Maps),
            RoleTemp = var:set_var(Role, day, ?var_day_log_holiday_arena_team_enter, [Type | List]),
            RoleTemp
    end.
do_save_log(Role, 4, _) -> log:save(join, {Role, ?LS("新版组队"), ?LS("玩家接受邀请")});
do_save_log(Role, 3, _) -> log:save(join, {Role, ?LS("新版组队"), ?LS("玩家发出邀请")});
do_save_log(Role, 2, #{team_role_id := {Rid, Sid}}) -> log:save(join, {Role, ?LS("新版组队"), ?LS("首次队长挑战"), 1, 0, util:fbin(?LS("队友id:~w_~ts"), [Rid, Sid])});
do_save_log(Role, 2, _) -> log:save(join, {Role, ?LS("新版组队"), ?LS("首次队长挑战"), 1, 0, ?LS("队友id:[]")});
do_save_log(Role, 1, _) -> log:save(join, {Role, ?LS("新版组队"), ?LS("进入组队界面")});
do_save_log(_Role, _, _) -> ok.

%% @doc 获取排行榜
-spec get_rank(#role{}, pos_integer(), pos_integer()) -> list().
get_rank(Role = #role{id = RoleId, pid = RolePid}, StarNum, Num) ->
    case is_open(Role) of
        {true, Period, _EndTime} ->
            MainId = holiday_arena_team_db:get_main_id(RoleId, Period),
            ConnPid = get('@conn_pid'),
            erlang:spawn(fun() -> do_get_rank(MainId, ConnPid, RoleId, StarNum, Num) end);
        _ ->
            notice:alert(?T("活动未开启")),
            sys_conn:pack_send(29025, {0, []})
    end.
do_get_rank(MainId, ConnPid, RoleId, StarNum, Num) ->
    MyRank = cluster_lib:call(MainId, holiday_arena_team_db, get_role_rank, [RoleId]),
    TeamRoles = case cluster_lib:call(MainId, holiday_arena_team_db, get_rank_roles, [StarNum, Num]) of
                    RankInfosT when is_list(RankInfosT) -> RankInfosT;
                    _ -> []
                end,
    sys_conn:pack_send(ConnPid, 29025, {MyRank, TeamRoles}).

%% @doc 是否开启
-spec is_open(#role{}) -> true | false.
is_open(#role{lev = Lev}) ->
    LimitLev = holiday_arena_team_data:get_const(team_open_lev),
    LimitOpenDay= holiday_arena_team_data:get_const(team_open_day),
    OpenDay = date:open_srv_day(),
    Data = date:unixtime(),
    case Lev >= LimitLev andalso OpenDay >= LimitOpenDay of
        true ->
            case sys_env:get(holiday_arena_team_info) of
                {Period, open, EndTime} when Data < EndTime -> {true, Period, EndTime};
                {Period, idle, _} -> {false, Period};
                _ -> false
            end;
        _ ->
            false
    end.

%% 转换为日志数据
to_round_log(#combat_result{action_count = ActionCount, replay_id = ReplayId, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}
        , Round, AtkDefens, DefDefens) ->
    {APower, APlist, AEndHp} = to_p_list(AStatInfo),
    {BPower, BPlist, BEndHp} = to_p_list(BStatInfo),
    {RoleId, AHallowsId, AHallowsLookId, ASpriteLev, ASprites, AFormationType, AName} = case lists:keyfind(Round, #holiday_arena_team_defense_role.pos, AtkDefens) of
             #holiday_arena_team_defense_role{id = RoleIdT, name = ANameT, formation_type = AFormationTypeT, hallows_id = AHallowsIdT, hallows_look_id = AHallowsLookIdT, sprite_lev = ASpriteLevT, sprites = ASpritesT} ->
                 {RoleIdT, AHallowsIdT, AHallowsLookIdT, ASpriteLevT, ASpritesT, AFormationTypeT, ANameT};
             _ -> {{0,<<>>}, 1, 0, 0, [], 1, <<>>}
         end,
    {TarId, BHallowsId, BHallowsLookId, BSpriteLev, BSprites, BFormationType, BName} = case lists:keyfind(Round, #holiday_arena_team_defense_role.pos, DefDefens) of
             #holiday_arena_team_defense_role{id = BRoleIdT, name = BNameT, formation_type = BFormationTypeT, hallows_id = BHallowsIdT, hallows_look_id = BHallowsLookIdT, sprite_lev = BSpriteLevT, sprites = BSpritesT} ->
                 {BRoleIdT, BHallowsIdT, BHallowsLookIdT, BSpriteLevT, BSpritesT, BFormationTypeT, BNameT};
             _ -> {{0,<<>>}, 1, 0, 0, [], 1, <<>>}
         end,
    %% @todo 这里加个录像id引起,因为录像模块在录像id30秒内没引用会删除 lfl.2019.8.31
    combat_replay_mgr:acc_replay_reference(ReplayId),
    #holiday_arena_team_log_info{
        id = ReplayId
        ,round = ActionCount
        ,ret = ResultT
        ,time = date:unixtime()

        ,a_id = RoleId
        ,a_name = AName
        ,a_power = APower
        ,a_formation_type = AFormationType
        ,a_order = Round
        ,a_end_hp = AEndHp
        ,a_hallows_id = AHallowsId       %% 神器id
        ,a_hallows_look_id = AHallowsLookId  %% 神器幻化id
        ,a_sprite_lev = ASpriteLev       %%  精灵等级
        ,a_sprites = ASprites         %%  精灵布阵

        ,b_id = TarId
        ,b_name = BName
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_order = Round
        ,b_end_hp = BEndHp
        ,b_hallows_id = BHallowsId       %% 神器id
        ,b_hallows_look_id = BHallowsLookId  %% 神器幻化id
        ,b_sprite_lev = BSpriteLev       %%  精灵等级
        ,b_sprites = BSprites         %%  精灵布阵

        ,a_plist = APlist
        ,b_plist = BPlist
    }.
to_p_list(StatInfo) ->
    Fun = fun(#{pos := Pos, object_id := ObjectId, hurt := Hurt, curt := Curt, be_hurt := BeHurt, extra_data:= ExtraData, star := Star, power := Power, lev := Lev, object_bid := ObjectBid, hp := Hp, hp_max := HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
        ReplayP =
            #holiday_arena_team_log_partner{
                pos = combat_target:logic_pos(Pos)
                ,id = ObjectId
                ,bid = ObjectBid
                ,lev = Lev
                ,star = Star
                ,power = Power
                ,skin_id = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)
                ,resonate_lev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)
                ,hurt = Hurt
                ,be_hurt = BeHurt
                ,curt = Curt
            },
        {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
          end,
    {AllPower, PList, AllHp, AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:ceil(AllHp*100/AllMaxHp)}.

to_combat_log(AtkInfo, DefInfo, {AtkOldRank, AtkRank, AtkScore, AtkOldScore}, {DefOldRank, DefRank, DefScore, DefOldScore}, Ret, WinCount, LoseCount, ReplayList) ->
    case lists:keyfind(?true, #holiday_arena_team_log_face.is_leader, AtkInfo) of
        #holiday_arena_team_log_face{id = AtkId, name = Name} ->
            case lists:keyfind(?true, #holiday_arena_team_log_face.is_leader, DefInfo) of
                #holiday_arena_team_log_face{id = Id2, name = Name2} ->
                    AtkPower = lists:sum([PowerT || {_, #holiday_arena_team_log_info{a_power = PowerT}}<- ReplayList]),
                    DefPower = lists:sum([PowerT || {_, #holiday_arena_team_log_info{b_power = PowerT}}<- ReplayList]),
                    #holiday_arena_team_log{
                        atk_id = AtkId
                        ,atk_name = Name
                        ,atk_face = AtkInfo
                        ,atk_power = AtkPower
                        ,atk_ole_rank = AtkOldRank
                        ,atk_rank = AtkRank
                        ,atk_ole_score = AtkScore
                        ,atk_score = AtkOldScore

                        ,def_id = Id2
                        ,def_name = Name2
                        ,def_face = DefInfo
                        ,def_power = DefPower
                        ,def_ole_rank = DefOldRank
                        ,def_rank = DefRank
                        ,def_ole_score = DefScore
                        ,def_score = DefOldScore

                        ,ret = Ret
                        ,win_count = WinCount
                        ,lose_count = LoseCount

                        ,replay_list = ReplayList
                        ,time = date:unixtime()
                    };
                _ ->
                    ?ERR("战斗结算时，对手数据找不到队长:~w", [DefInfo]),
                    skip
            end;
        _ ->
            ?ERR("战斗结算时，进攻方找不到队长:~w", [AtkInfo]),
            skip
    end.
