%%----------------------------------------------------
%% 组队竞技场-角色模块
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_team_member).
-export([
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("assets.hrl").
-include("trigger.hrl").
-include("arena_team.hrl").
-include("login.hrl").
-include("formation.hrl").
-include("var.hrl").
-include("mail.hrl").

-export([
    add/2
    ,del/1
    ,team_id/1
    ,apply_handle/2

    ,update_member/2
    ,apply_update_time/1

    ,get_formation_ids/1

    ,point/1

    ,login/1
    ,logout/1
]).

new_period_init_data(MArenaTeam, TeamId, Peirod) ->
    MArenaTeam#m_arena_team{
        team_id = TeamId
        ,period = Peirod
        ,old_data = [MArenaTeam#m_arena_team{old_data = []}]
        ,combat_count = 0
        ,award_list = []
        ,point_info = []
    }.

%% @doc 登录处理
-spec login(role_id()) -> ok.
login(Role = #role{id  = RoleId, m_mail = Mails, lev = Lev, m_arena_team = MArenaTeam = #m_arena_team{period = OldPeirod}}) ->
    TeamId = arena_team_db:get_role_team_id(RoleId),
    set_on_off_line(RoleId, TeamId, ?true),
    {Peirod, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    NRole = #role{m_arena_team = #m_arena_team{old_data = OldData}} =
    if
        %% 角色赛季大于当前赛季 意味着已处理结算了，不在同步数据
        OldPeirod > Peirod, StateName == combat_end -> Role;
        OldPeirod > Peirod ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, TeamId, Peirod),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{team_id = TeamId, period = Peirod, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        %% 角色赛季小于于当前赛季 意味着当前赛季没打过，初始化数据，如果状态是combat_end 则结算掉
        OldPeirod < Peirod, StateName == combat_end ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, TeamId, Peirod + 1),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{team_id = TeamId, period = Peirod + 1, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        OldPeirod < Peirod ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, TeamId, Peirod),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{team_id = TeamId, period = Peirod, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        %% 角色赛季等于当前赛季 意味着要处理同步次数操作，如果状态是combat_end 则结算掉
        OldPeirod == Peirod, StateName == combat_end ->
            Role1 = update_count(Role, TeamId),
            do_init_new_period(Role1, Peirod);
        OldPeirod == Peirod, StateName == open_team ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, TeamId, Peirod),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{team_id = TeamId, period = Peirod, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        TeamId == {0, <<>>} ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, TeamId, Peirod),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{team_id = TeamId, period = Peirod, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        true ->
            update_count(Role, TeamId)
    end,

    case Lev > 50 of
        true -> role:set_ms_timer(arena_update_time, 200000, {?MODULE, apply_update_time, []});
        _ -> skip
    end,

    calc_point(NRole),

    IsJoin = case OldData of
                 [#m_arena_team{combat_count = OldCount} | _] when OldCount > 0 -> true;
                 _ -> false
             end,

    NewRole =
        case var:get_var(NRole, other, ?var_other_arena_team_mail, ?false) of
            ?false ->
                case sys_env:get(arena_team_main_info, {local, sys_lib:srv_id()}) of
                    {cluster, _MainSrvId} when IsJoin == true ->
                        DoMail = [Mail||Mail = #mail{subject = Sub} <- Mails, Sub == <<"组队竞技场排行奖励"/utf8>> orelse Sub == <<"组队竞技场排行奖励补发"/utf8>>],
                        Ranks = sys_env:get(gm_update_zone_rank2, []),
                        RankIds = lists:flatten([IdsT ||{_, IdsT} <- Ranks]),
                        case lists:member(RoleId, RankIds) of
                            false when DoMail == [] ->
                                case catch ets:member(gm_send_mail, RoleId) of
                                    false ->
                                        Title = ?T("组队竞技场排行奖励补发"),
                                        {MailAssets, MailItems} = format:split_assets_items([{30,800},{3,100},{1,200000}]),
                                        Content = ?T("亲爱的冒险者大人：您在上赛季的组队竞技场结算排名中获得了100名+的好名次，为您发放如下奖励，请继续加油。目前组队竞技场奖励发放异常已修复，排行榜结算奖励已重新给各位冒险者大人发放，异常发放的奖励将不作回收，感谢冒险者大人们的热心反馈，祝游戏愉快。"),
                                        Mail = {Title, Content, MailAssets, MailItems, util:fbin(?LS("组队竞技场排行奖励补发"), [])},
                                        NRole1_1 = var:set_var(NRole, other, ?var_other_arena_team_mail, 2),
                                        ?INFO("玩家[~ts]领取到了组队竞技场邮件", [Role#role.name]),
                                        {ok, NRole1} = mail:add(NRole1_1, Mail),
                                        NRole1;
                                    _ ->
                                        NRole1 = var:set_var(NRole, other, ?var_other_arena_team_mail, ?true),
                                        NRole1
                                end;
                            _ ->
                                NRole1 = var:set_var(NRole, other, ?var_other_arena_team_mail, ?true),
                                NRole1
                        end;
                    _ ->
                        NRole1 = var:set_var(NRole, other, ?var_other_arena_team_mail, ?true),
                        NRole1
                end;
            _ ->
                NRole
        end,
    {ok, NewRole}.

update_count(Role = #role{m_arena_team = MArenaTeam = #m_arena_team{award_list = AwardList}}, TeamId) ->
    Count = arena_team_db:get_team_combat_count(TeamId),
    AwardData = arena_team_data:count_award(),
    Fun = fun({AwardId, NeedCount}, Acc) ->
        case lists:keyfind(AwardId, 1, AwardList) of
            {AwardId, ?arena_team_award_state_none} when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            {AwardId, State} ->
                [{AwardId, State} | Acc];
            _ when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            _ ->
                [{AwardId, ?arena_team_award_state_none} | Acc]
        end
          end,
    NewAwardList = lists:foldl(Fun, [], AwardData),
    NMArenaTeam = MArenaTeam#m_arena_team{team_id = TeamId, award_list = NewAwardList, combat_count = Count},
    Role#role{m_arena_team = NMArenaTeam}.

calc_point(#role{id = RoleId, m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) ->
    case arena_team_db:get_team_invite(RoleId) =/= [] of
        true ->
            put(arena_team_piont, [{3, ?true}]);
        _ -> skip
    end;
calc_point(#role{id = RoleId, login = #login{prev_logout_time = LogOutTime}, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{id = TeamId, leader_id = LeaderId, join_num = JoinNum, join_list = JoinList} ->
            LogList = arena_team_db:get_team_log(TeamId),
            LogPoint = case [Time || #arena_team_log{time = Time} <- LogList, Time > LogOutTime] of
                           [] -> ?false;
                           _ -> ?true
                       end,

            JoinPoin = case RoleId == LeaderId andalso JoinNum < ?arena_team_max_num andalso JoinList =/= [] of
                           true -> ?true;
                           _ -> ?false
                       end,
            SayHistory = arena_team_db:get_team_msg(TeamId),
            SayPoint =
            case [{RInfo, Channel, Len, Msg, Time} || {Time, {RInfo, Channel, Len, Msg, _}} <- SayHistory, Time >= LogOutTime] of
                L = [_ | _] -> ?true;
                _ -> ?false
            end,
            put(arena_team_piont, [{1, LogPoint},  {2, JoinPoin}, {3, ?false}, {4, SayPoint}]);
        _ ->
            case arena_team_db:get_team_invite(RoleId) =/= [] of
                true ->
                    put(arena_team_piont, [{3, ?true}]);
                _ -> skip
            end
    end.

%% @doc 角色退出
-spec logout(#role{}) -> ok.
logout(Role = #role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    update_member(Role, logout),
    set_on_off_line(RoleId, TeamId, ?false),
    ok.

set_on_off_line(RoleId, TeamId, Flag) ->
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{team_members = Members} ->
            [role_lib:cast(by_id, TId, {arena_team_member, apply_handle, [{member_online, RoleId, Flag}]}) ||
                #arena_team_member{id = TId} <- Members, TId =/= RoleId],
            ok;
        _ -> ok
    end.

%% @doc 红点计算
-spec point(#role{}) -> ok.
point(Role = #role{id = RoleId, m_arena_team = #m_arena_team{team_id = TeamId}}) ->
    List =
    case erase(arena_team_piont) of
        L when is_list(L) -> L;
        _ -> []
    end,
    case arena_team_db:get_team_by_id(TeamId) of
        #arena_team{leader_id = RoleId, join_num = JoinNum, join_list = JoinList} when JoinNum < ?arena_team_max_num andalso JoinList =/= [] ->
            sys_conn:pack_send(27215, {lists:keystore(2, 1, List, {2, ?true})}),
            {ok, Role};
        _ ->
            sys_conn:pack_send(27215, {lists:keystore(2, 1, List, {2, ?false})}),
            {ok, Role}
    end.

%% @doc 刷新队伍成员数据
-spec apply_update_time(#role{}) -> ok.
apply_update_time(Role) ->
    update_member(Role, time_out),
    role:set_ms_timer(arena_update_time, 200000, {?MODULE, apply_update_time, []}),
    ok.

%% @doc 刷新队伍成员数据
-spec update_member(role_id(), guild_id()) -> ok.
update_member(Role = #role{m_arena_team = #m_arena_team{team_id = TeamId}}, _Type) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == combat_end orelse StateName == idle of
        true -> ok;
        _ ->
            TeamRole = arena_team_lib:to_team_member(Role),
            arena_team:cast(by_id, TeamId, {update_member, TeamRole})
    end.

%% @doc 获取上阵伙伴id
-spec get_formation_ids(role_id()) -> ok.
get_formation_ids(#role{m_arena_team = #m_arena_team{team_id = {0, <<>>}}}) -> [];
get_formation_ids(Role) ->
    {_, _, _, StateName} = sys_env:get(arena_team_state, {0, 0, 0, idle}),
    case StateName == combat_end orelse StateName == idle of
        true ->
            #formation_sys{pos_info = PosInfo} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA_TEAM),
            [ParId|| #formation_pos{id = ParId}<- PosInfo];
        _ ->
            []
    end.

%% @doc 增加队伍成员
-spec add(role_id(), guild_id()) -> ok.
add(RoleId, GuildId) ->
    ets:insert(arena_role_team, {RoleId, GuildId}).

%% @doc 删除队伍成员信息
-spec del(role_id()) -> ok.
del(RoleId) ->
    ets:delete(arena_role_team, RoleId).

%% @doc 根据角色ID查队伍ID
-spec team_id(role_id()) -> {ok, guild_id()} | {error, atom()}.
team_id(RoleId) ->
    arena_team_db:get_role_team_id(RoleId).

%% @doc 队伍回调方法
apply_handle(Role, update_team) -> %% 刷新队伍处理
    sys_conn:pack_send(27222, {2}),
    {ok, Role};
apply_handle(Role = #role{m_arena_team = MArenaTeam}, {new_team, TeamId}) -> %% 加入队伍处理
    sys_conn:pack_send(27222, {1}),
    {ok, Role#role{m_arena_team = MArenaTeam#m_arena_team{team_id = TeamId}}};
apply_handle(Role, new_join_req) -> %% 新的入队申请
    sys_conn:pack_send(27222, {3}),
    point(Role),
    {ok, Role};
apply_handle(Role, new_team_invite) -> %% 新的邀请
    sys_conn:pack_send(27222, {4}),
    {ok, Role};
apply_handle(Role = #role{m_arena_team = MArenaTeam}, team_out_role) -> %% 被踢出队伍
    notice:alert(?T("你被踢出队伍")),
    sys_conn:pack_send(27222, {5}),
    {ok, Role#role{m_arena_team = MArenaTeam#m_arena_team{team_id = {0, <<>>}}}};
apply_handle(Role = #role{m_arena_team = MArenaTeam = #m_arena_team{}}, {update_rival_info, RivalInfo}) -> %% 刷新对手
    sys_conn:pack_send(27251, {RivalInfo}),
    {ok, Role#role{m_arena_team = MArenaTeam#m_arena_team{point_info = [{1, date:unixtime()}]}}};
apply_handle(Role = #role{m_arena_team = #m_arena_team{}}, {change_rank, _NewRank, _Score}) -> %% 刷新了积分/排行
    sys_conn:pack_send(27222, {2}),
    {ok, Role};
apply_handle(Role = #role{id  = RoleId, m_arena_team = MArenaTeam = #m_arena_team{award_list = AwardList}}, {combat_over}) -> %% 战斗结算了
    AwardData = arena_team_data:count_award(),
    TeamId = arena_team_db:get_role_team_id(RoleId),
    Count = arena_team_db:get_team_combat_count(TeamId),
    Fun = fun({AwardId, NeedCount}, Acc) ->
        case lists:keyfind(AwardId, 1, AwardList) of
            {AwardId, ?arena_team_award_state_none} when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            {AwardId, State} ->
                [{AwardId, State} | Acc];
            _ when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            _ ->
                [{AwardId, ?arena_team_award_state_none} | Acc]
        end
          end,
    NewAwardList = lists:foldl(Fun, [], AwardData),
    NMArenaTeam = MArenaTeam#m_arena_team{team_id = TeamId, award_list = NewAwardList, combat_count = Count},
    NRole = Role#role{m_arena_team = NMArenaTeam},
    ?DEBUG("执行奖励计算"),
    sys_conn:pack_send(27222, {6}),
    {ok, NRole};
apply_handle(Role = #role{m_arena_team = MArenaTeam = #m_arena_team{award_list = AwardList}}, {update_combat_count, Count}) -> %% 
    AwardData = arena_team_data:count_award(),
    Fun = fun({AwardId, NeedCount}, Acc) ->
        case lists:keyfind(AwardId, 1, AwardList) of
            {AwardId, ?arena_team_award_state_none} when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            {AwardId, State} ->
                [{AwardId, State} | Acc];
            _ when Count >= NeedCount ->
                [{AwardId, ?arena_team_award_state_award} | Acc];
            _ ->
                [{AwardId, ?arena_team_award_state_none} | Acc]
        end
          end,
    NewAwardList = lists:foldl(Fun, [], AwardData),
    NMArenaTeam = MArenaTeam#m_arena_team{award_list = NewAwardList, combat_count = Count},
    NRole = Role#role{m_arena_team = NMArenaTeam},
    ?DEBUG("执行奖励计算"),
    sys_conn:pack_send(27222, {6}),
    {ok, NRole};
apply_handle(Role, new_member) -> %% 新成员加入
%%    arena_team_lib:team_all_info(Role),
    sys_conn:pack_send(27222, {2}),
    point(Role),
    {ok, Role};
apply_handle(Role = #role{m_arena_team = MArenaTeam}, {change_state, open_team, NewPeriod}) -> %% 挑战结算后 把队伍干掉
    sys_conn:pack_send(27222, {2}),
    {ok, Role#role{m_arena_team = #m_arena_team{old_data = [MArenaTeam#m_arena_team{old_data = []}], team_id = {0, <<>>}, period = NewPeriod, point_info = [], combat_count = 0, award_list = []}}};
apply_handle(Role = #role{m_arena_team = MArenaTeam}, {change_state, idle, NewPeriod}) -> %% GM命令 把队伍干掉
    sys_conn:pack_send(27222, {2}),
    {ok, Role#role{m_arena_team = #m_arena_team{old_data = [MArenaTeam#m_arena_team{old_data = []}], team_id = {0, <<>>}, period = NewPeriod, point_info = [], combat_count = 0, award_list = []}}};
apply_handle(Role, {change_state, combat_end, NewPeriod}) -> %% 计算期后 队伍清除，奖励补发
    sys_conn:pack_send(27222, {2}),
    NewRole = do_init_new_period(Role, NewPeriod),
    {ok, NewRole};
apply_handle(Role, {change_state, _}) -> %% 组队竞技场状态变更
    sys_conn:pack_send(27222, {2}),
    {ok, Role};
apply_handle(Role, update_count) -> %% 组队竞技场次数变更
    sys_conn:pack_send(27222, {2}),
    {ok, Role};
apply_handle(Role = #role{m_arena_team = MArenaTeam}, team_quit) -> %% 退出队伍处理
    sys_conn:pack_send(27211, {?true, ?T("已退出队伍")}),
    {ok, Role#role{m_arena_team = MArenaTeam#m_arena_team{team_id = {0, <<>>}}}};
apply_handle(Role, {say, SayData}) -> %% 聊天处理
    sys_conn:pack_send(12761, SayData),
    {ok, Role};
apply_handle(Role, {translate_broadcast, SayData}) -> %% 聊天翻译处理
    sys_conn:pack_send(12763, SayData),
    {ok, Role};
apply_handle(Role, {member_online, RoleId, Flag}) -> %% 成员上下线
    sys_conn:pack_send(27227, {RoleId, Flag}),
    {ok, Role};
apply_handle(Role, Msg) ->
    ?ERR("组队竞技场存在未处理的消息:~w", [Msg]),
    {ok, Role}.

%% 新赛季后处理奖励补发
do_init_new_period(Role = #role{m_arena_team = MArenaTeam = #m_arena_team{period = Peirod, award_list = List}}, NewPeriod) when NewPeriod == Peirod ->
    Fun = fun({Id, State}, Acc) ->
        case State == ?arena_team_award_state_award of
            true ->
                Award = arena_team_data:get_count_award(Id),
                Award ++ Acc;
            _ ->
                Acc
        end
    end,
    Awards = lists:foldl(Fun, [], List),
    case lists:foldl(Fun, [], List) of
        [] ->
            NewMArenaTeam = new_period_init_data(MArenaTeam, {0, <<>>}, Peirod + 1),
            Role#role{m_arena_team = NewMArenaTeam};
%%            Role#role{m_arena_team = #m_arena_team{period = NewPeriod + 1, old_data = [MArenaTeam#m_arena_team{old_data = []}]}};
        _ ->
            {Assets, Items} = format:split_assets_items(Awards),
            {ok, NewRoleT} = mail:add(Role, {util:fbin(?T("~ts奖励补发"), [?T("组队竞技场挑战次数")]), color:msg(?T("冒险者大人：\n这是您在~ts中未领取的奖励。请注意查收"), [{green, ?T("组队竞技场")}]), Assets, Items, ?T("组队竞技场挑战次数奖励补发"), ?day_s + date:unixtime()}),
            NewMArenaTeam = new_period_init_data(MArenaTeam, {0, <<>>}, Peirod + 1),
            NewRoleT#role{m_arena_team = NewMArenaTeam}
%%            NewRoleT#role{m_arena_team = #m_arena_team{period = NewPeriod + 1, old_data = [MArenaTeam#m_arena_team{old_data = []}]}}
    end;
do_init_new_period(Role, _) -> Role.
