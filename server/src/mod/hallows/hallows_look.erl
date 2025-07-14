%%----------------------------------------------------
%% 圣器幻化
%%
%% @author 
%%----------------------------------------------------
-module(hallows_look).
-export([
    gm/2
    ,login_online/1
    ,login/1
    ,get_look/2
    ,push_base/1
    ,push_quest/1
    ,push_quest/2
    ,update_quest/3
    ,commit_quest/2
    ,level_up/2
    ,open_check/1
    ,unlock/2
    ,dress/4
    ,apply_look_timeout/2
    ,calc_look_attr/1
    ,get_look_id/1
    ,arena_elite_activate/1
    ,arena_cluster_champion_activate/1
    ,arena_peak_champion_activate/1
]).
-export([
    gm_arena_elite_activate/0
]).
-include("common.hrl").
-include("role.hrl").
-include("hallows.hrl").
-include("quest.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("timer.hrl").
-include("assets.hrl").

gm_arena_elite_activate() ->
    role_group:apply(world, {?MODULE, arena_elite_activate, []}).

%% 解锁神器幻化
gm(Role, {open, Id}) ->
    activate(Role, Id).

%% 在线玩家任务修正处理
-spec login_online(#role{}) -> {ok, #role{}}.
login_online(Role = #role{m_hallows = MHallows = #m_hallows{look_list = LookList, look_quest_list = QuestList}}) ->
    NewQuestList = quest_revise:do_list(Role, hallows_look_quest, QuestList),
    NRole = set_look_timer(LookList, Role#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}}),
    NRole1 = check_new_quest(NRole),
    NRole2 = compensate(NRole1, QuestList),
    NewRole = login_check_activate(NRole2),
    push_quest(NewRole),
    {ok, NewRole}.

%% 登陆处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_hallows = #m_hallows{look_list = LookList, look_quest_list = QuestList}}) ->
    QuestList1 = quest_revise:do_list(Role, hallows_look_quest, QuestList),
    {NewQuestList, Role1 = #role{m_hallows = MHallows}} = quest:load_quest(QuestList1, [], hallows_look_quest, Role),
    NRole = set_look_timer(LookList, Role1#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}}),
    {ok, NRole1} = arena_elite_activate(NRole),
    NRole2 = check_new_quest(NRole1),
    NRole3 = compensate(NRole2, QuestList),
    NRole4 = login_check_activate(NRole3),
    {ok, NewRole} = arena_cluster_champion_activate(NRole4),
    {ok, NewRole2} = arena_peak_champion_activate(NewRole),
    {ok, NewRole2}.

%% @doc 推送任务信息
-spec push_quest(#role{}) -> ok.
push_quest(Role = #role{m_hallows = #m_hallows{look_quest_list = QuestList}}) ->
    CliList = [to_cli(I) || I = #quest{id = Id} <- QuestList, check_quest_to_cli(Role, Id)],
    sys_conn:pack_send(24128, {CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(24129, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Finish, TarVal, Val};
to_cli(#quest{id = Id, finish = Finish, progress = []}) ->
    {Id, Finish, 1, 1}.

%% 判断任务是否需要传到客户端
check_quest_to_cli(Role, Id) ->
    #hallows_quest_data{hid = HId} = hallows_data:get_look_quest(Id),
    get_look(Role, HId) == false.

%% 获取幻化信息
-spec get_look(#role{}, pos_integer()) -> #hallows_looks{} | false.
get_look(#role{m_hallows = #m_hallows{look_list = List}}, LookId) ->
    case lists:keyfind(LookId, #hallows_looks.id, List) of
        HallowsLook = #hallows_looks{} ->
            HallowsLook;
        false -> false
    end.

%% 推送基础数据
-spec push_base(#role{}) -> ok.
push_base(#role{m_hallows = #m_hallows{look_list = LookList}}) ->
    sys_conn:pack_send(24125, {LookList}),
    ok.

%% 推送数据变化（得保证该ID的幻化必须存在）
-spec push_base(#role{}, pos_integer()) -> ok.
push_base(Role, LookId) ->
    HallowsLook = get_look(Role, LookId),
    sys_conn:pack_send(24126, {HallowsLook}),
    ok.

%% 精英赛激活
-spec arena_elite_activate(#role{}) -> {ok, #role{}}.
arena_elite_activate(Role) ->
    case arena_elite_lib:get_rank_info(Role) of
        {0, 0, _, _} ->
            {ok, Role};
        {MyRank, AwardLev, EndTime2, EndTime} ->
            Role1 = arena_elite_activate(Role, AwardLev, EndTime2),
            Role2 = avatar:arena_elite_activate(Role1, AwardLev, EndTime2),
            NRole = honor:arena_elite_activate(Role2, MyRank, EndTime),
            {ok, NRole};
        _ ->
            ?ERR("~ts调用获取精英赛激活超时", [Role#role.name]),
            {ok, Role}
    end.

%% 激活幻化
-spec arena_elite_activate(#role{}, pos_integer(), pos_integer()) -> #role{}.
arena_elite_activate(Role = #role{m_hallows = MHallows = #m_hallows{look_list = List}}, Lev, EndTime) ->
    case arena_elite_data:get_hallows_look(Lev) of
        LookId when is_integer(LookId) andalso LookId =/= 0 ->
            case hallows_data:get_look(LookId) of
                #hallows_look_data{} ->
                    case get_look(Role, LookId) of
                        false ->
                            ?INFO("【~ts】激活了【Id:~w】【段位:~w】【时间:~w】幻化", [Role#role.name, LookId, Lev, EndTime]),
                            NewHallowsLook = #hallows_looks{id = LookId, endtime = EndTime},
                            NewList = lists:keystore(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole;
                        #hallows_looks{endtime = 0} ->  %% 已经获得无限时间版本
                            Role;
                        #hallows_looks{endtime = EndTime} -> %% 已经在本周期内获得
                            Role;
                        HallowsLook = #hallows_looks{endtime = OldEndTime} ->  %% 获得了不同结束时间内的幻化
                            ?INFO("【~ts】【段位:~w】获得了不同时间版本的神器幻化【Id:~w】【老时间:~w】【新时间:~w】", [Role#role.name, Lev, LookId, OldEndTime, EndTime]),
                            NewEndTime = util:if_true(OldEndTime =:= 0 orelse OldEndTime >= EndTime, OldEndTime, EndTime),
                            NewHallowsLook = HallowsLook#hallows_looks{endtime = NewEndTime},
                            NewList = lists:keyreplace(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole
                    end;
                _ ->
                    ?ERR("【~ts】尝试解锁不存在的精英幻化皮肤【~w】段位【~w】", [Role#role.name, LookId, Lev]),
                    Role
            end;
        _ ->
            Role
    end.

%% 跨服冠军赛激活
-spec arena_cluster_champion_activate(#role{}) -> {ok, #role{}}.
arena_cluster_champion_activate(Role = #role{id = RoleId}) ->
    List = sys_env:get(arena_cluster_champion_hallows_look, []),
    Now = date:unixtime(),
    case lists:keyfind(RoleId, 1, List) of
        {RoleId, Rank, EndTime} when EndTime > Now ->
            NRole = arena_cluster_champion_activate(Role, Rank, EndTime),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% 跨服冠军赛激活幻化
-spec arena_cluster_champion_activate(#role{}, pos_integer(), pos_integer()) -> #role{}.
arena_cluster_champion_activate(Role = #role{m_hallows = MHallows = #m_hallows{look_list = List}}, Rank, EndTime) ->
    case Rank > 0 andalso Rank =< arena_cluster_champion_data:get_const(hallowskin_reward_rank) of
        true ->
            LookId = 1,    %% 跨服冠军赛神器皮肤ID，死神镰刀
            case hallows_data:get_look(LookId) of
                #hallows_look_data{} ->
                    case get_look(Role, LookId) of
                        false ->
                            ?INFO("【~ts】激活了【Id:~w】【排名:~w】【时间:~w】幻化", [Role#role.name, LookId, Rank, EndTime]),
                            NewHallowsLook = #hallows_looks{id = LookId, endtime = EndTime},
                            NewList = lists:keystore(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole;
                        #hallows_looks{endtime = 0} ->  %% 已经获得无限时间版本
                            Role;
                        #hallows_looks{endtime = EndTime} -> %% 已经在本周期内获得
                            Role;
                        HallowsLook = #hallows_looks{endtime = OldEndTime} ->  %% 获得了不同结束时间内的幻化
                            ?INFO("【~ts】【排名:~w】获得了不同时间版本的神器幻化【Id:~w】【老时间:~w】【新时间:~w】", [Role#role.name, Rank, LookId, OldEndTime, EndTime]),
                            NewEndTime = util:if_true(OldEndTime =:= 0 orelse OldEndTime >= EndTime, OldEndTime, EndTime),
                            NewHallowsLook = HallowsLook#hallows_looks{endtime = NewEndTime},
                            NewList = lists:keyreplace(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole
                    end;
                _ ->
                    ?ERR("【~ts】尝试解锁不存在的跨服冠军赛幻化皮肤【~w】排名【~w】", [Role#role.name, LookId, Rank]),
                    Role
            end;
        _ ->
            ?ERR("【~ts】尝试解锁跨服冠军赛幻化皮肤排名【~w】却不足", [Role#role.name,  Rank]),
            Role
    end.

%% 巅峰冠军赛激活
-spec arena_peak_champion_activate(#role{}) -> {ok, #role{}}.
arena_peak_champion_activate(Role = #role{id = RoleId}) ->
    List = sys_env:get(arena_peak_champion_hallows_look, []),
    Now = date:unixtime(),
    case lists:keyfind(RoleId, 1, List) of
        {RoleId, Rank, EndTime} when EndTime > Now ->
            NRole = arena_peak_champion_activate(Role, Rank, EndTime),
            {ok, NRole};
        _ ->
            {ok, Role}
    end.

%% 跨服冠军赛激活幻化
-spec arena_peak_champion_activate(#role{}, pos_integer(), pos_integer()) -> #role{}.
arena_peak_champion_activate(Role = #role{m_hallows = MHallows = #m_hallows{look_list = List}}, Rank, EndTime) ->
    case Rank > 0 andalso Rank =< arena_peak_champion_data:get_constant(hallowskin_reward_rank) of
        true ->
            LookId = 4,    %% 跨服冠军赛神器皮肤ID，死神镰刀
            case hallows_data:get_look(LookId) of
                #hallows_look_data{} ->
                    case get_look(Role, LookId) of
                        false ->
                            ?INFO("【~ts】激活了【Id:~w】【排名:~w】【时间:~w】幻化", [Role#role.name, LookId, Rank, EndTime]),
                            NewHallowsLook = #hallows_looks{id = LookId, endtime = EndTime},
                            NewList = lists:keystore(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole;
                        #hallows_looks{endtime = 0} ->  %% 已经获得无限时间版本
                            Role;
                        #hallows_looks{endtime = EndTime} -> %% 已经在本周期内获得
                            Role;
                        HallowsLook = #hallows_looks{endtime = OldEndTime} ->  %% 获得了不同结束时间内的幻化
                            ?INFO("【~ts】【排名:~w】获得了不同时间版本的神器幻化【Id:~w】【老时间:~w】【新时间:~w】", [Role#role.name, Rank, LookId, OldEndTime, EndTime]),
                            NewEndTime = util:if_true(OldEndTime =:= 0 orelse OldEndTime >= EndTime, OldEndTime, EndTime),
                            NewHallowsLook = HallowsLook#hallows_looks{endtime = NewEndTime},
                            NewList = lists:keyreplace(LookId, #hallows_looks.id, List, NewHallowsLook),
                            NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                            NRole = hallows:calc_all_hallows_attr(NRoleT),
                            NewRole = set_look_timer(NewList, NRole),
                            push_base(NewRole, LookId),
                            case is_push(Role) of
                                true -> sys_conn:pack_send(24127, {NewHallowsLook});
                                _ -> skip
                            end,
                            NewRole
                    end;
                _ ->
                    ?ERR("【~ts】尝试解锁不存在的巅峰冠军赛幻化皮肤【~w】排名【~w】", [Role#role.name, LookId, Rank]),
                    Role
            end;
        _ ->
            ?ERR("【~ts】尝试解锁巅峰冠军赛幻化皮肤排名【~w】却不足", [Role#role.name,  Rank]),
            Role
    end.

%% 激活
activate(Role = #role{m_hallows = MHallows = #m_hallows{look_list = List}}, LookId) ->
    Now = date:unixtime(),
    case hallows_data:get_look(LookId) of
        #hallows_look_data{time = Time} ->
            EndTime = util:if_true(Time =:= 0, 0, Now + Time),
            case get_look(Role, LookId) of
                false ->
                    NewHallowsLook = #hallows_looks{id = LookId, endtime = EndTime},
                    NewList = lists:keystore(LookId, #hallows_looks.id, List, NewHallowsLook),
                    NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                    NRole = hallows:calc_all_hallows_attr(NRoleT),
                    NewRole = set_look_timer(NewList, NRole),
                    push_base(NewRole, LookId),
                    case is_push(Role) of
                        true -> sys_conn:pack_send(24127, {NewHallowsLook});
                        _ -> skip
                    end,
                    {ok, NewRole};
                HallowsLook = #hallows_looks{endtime = OldEndTime} ->
                    NewEndTime = util:if_true(OldEndTime =:= 0 orelse OldEndTime >= EndTime, OldEndTime, EndTime),
                    NewHallowsLook = HallowsLook#hallows_looks{endtime = NewEndTime},
                    NewList = lists:keyreplace(LookId, #hallows_looks.id, List, NewHallowsLook),
                    NRoleT = Role#role{m_hallows = MHallows#m_hallows{look_list = NewList}},
                    NRole = hallows:calc_all_hallows_attr(NRoleT),
                    NewRole = set_look_timer(NewList, NRole),
                    push_base(NewRole, LookId),
                    case is_push(Role) of
                        true -> sys_conn:pack_send(24127, {NewHallowsLook});
                        _ -> skip
                    end,
                    {ok, NewRole}
            end;
        _ ->
            ?ERR("【~ts】尝试激活不存在的幻化神器【~w】", [Role#role.name, LookId]),
            {ok, Role}
    end.

%% @doc 设置幻化过期时间
-spec set_look_timer(#hallows_looks{} | list(), #role{}) -> #role{}.
set_look_timer([Look | T], Role) ->
    set_look_timer(T, set_look_timer(Look, Role));
set_look_timer(#hallows_looks{id = Id, endtime = EndTime}, Role) when EndTime =/= 0 ->
    Now = date:unixtime(),
    role_timer:set(#timer{id = {clear_look_timer, Id}, m = ?MODULE, f = apply_look_timeout, a = [Id], timeout = max(5, EndTime - Now + 5) * 1000}, Role);
set_look_timer(_Look, Role) ->
    Role.

%% @doc 幻化皮肤清零处理
-spec apply_look_timeout(#role{}, pos_integer()) -> {ok, #role{}} | ok.
apply_look_timeout(Role = #role{m_hallows = MHallows = #m_hallows{look_list = LookList}}, LookId) ->
    Now = date:unixtime(),
    case lists:keyfind(LookId, #hallows_looks.id, LookList) of
        #hallows_looks{endtime = 0} ->
            ok;
        #hallows_looks{endtime = EndTime, eqm_hallows = HallowsId} when Now >= EndTime ->
            NewLookList = lists:keydelete(LookId, #hallows_looks.id, LookList),
            NRole = Role#role{m_hallows = MHallows#m_hallows{look_list = NewLookList}},
            NRoleT = hallows:calc_all_hallows_attr(NRole),
            NewRole = replace_hallows(NRoleT, HallowsId, 0),
            sys_conn:pack_send(24133, {LookId}),
            {ok, NewRole};
        _ ->
            ?ERR("~ts的神器幻化~w不存在，却执行过期操作", [Role#role.name, LookId]),
            ok
    end.

%% @doc 任务进度更新
-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update_quest(Role = #role{m_hallows = MHallows = #m_hallows{look_quest_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            NewRole = Role#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}},
            push_quest(NewRole, [NewQuest]),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
            push_quest(Role, [NewQuest]),
            Role#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}}
    end.

%% @doc 检查新任务
check_new_quest(Role = #role{lev = RLev, m_hallows = #m_hallows{hallows_list = List}}) ->
    case length(List) >= ?hallows_num andalso RLev >= hallows_data:get_const(illusion_open) of
        true ->
            do_check_new_quest(hallows_data:look_list_quest(), Role);
        _ ->
            Role
    end.
do_check_new_quest([], Role) ->
    Role;
do_check_new_quest([Id | T], Role = #role{m_hallows = MHallows = #m_hallows{look_quest_list = QuestList, look_list = LookList}}) ->
    #hallows_quest_data{hid = HId, progress = Progress} = hallows_data:get_look_quest(Id),
    case lists:keymember(HId, #hallows_looks.id, LookList) of
        true ->
            do_check_new_quest(T, Role);
        false ->
            case lists:keymember(Id, #quest.id, QuestList) of
                true ->
                    do_check_new_quest(T, Role);
                _ ->
                    Progress1 = quest_prog_init:do(Role, Progress, Id),
                    Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                                 [] -> ?true;
                                 _ -> ?false
                             end,
                    {NewProgress, Role1} = quest:load_progress(Progress1, hallows_look_quest, Id, [], Role),
                    NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress},
                    NewQuestList = [NewQuest | QuestList],
                    NRole = Role1#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}},
%%                    push_quest(NRole, [NewQuest]),
                    do_check_new_quest(T, NRole)
            end
    end.

%% @doc 角色升级
-spec level_up(#role{}, #role{}) -> {ok, #role{}}.
level_up(_, Role = #role{m_hallows = #m_hallows{look_quest_list = [], look_list = []}}) ->
    {ok, open_check(Role)};
level_up(_, Role) ->
    {ok, Role}.

%% @doc 检查是否开启
-spec open_check(#role{}) -> #role{}.
open_check(Role) ->
    NRole = check_new_quest(Role),
    push_quest(NRole),
    NRole.

%% @doc 提交任务
-spec commit_quest(#role{}, Id::pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit_quest(Role = #role{m_hallows = MHallows = #m_hallows{look_quest_list = QuestList}}, Id) ->
    case hallows_data:get_look_quest(Id) of
        #hallows_quest_data{items = Items, hid = HId} ->
            case lists:keyfind(Id, #quest.id, QuestList) of
                #quest{finish = ?quest_status_reward} ->
                    {false, ?T("任务已提交")};
                Q = #quest{finish = ?quest_status_true} ->
                    GL = format:val_to_gain(Items, hallows_quest),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NewQuest = Q#quest{finish = ?quest_status_reward},
                            NewQuestList = lists:keyreplace(Id, #quest.id, QuestList, NewQuest),
                            Role2 = Role1#role{m_hallows = MHallows#m_hallows{look_quest_list = NewQuestList}},
                            push_quest(Role2, [NewQuest]),
                            NRole = check_activate(Role2, HId),
                            log:log_gain(GL, Role, NRole, ?LS("神器幻化任务"), util:fbin("id:~w", [Id])),
                            {ok, NRole}
                    end;
                #quest{} ->
                    {false, ?T("任务未完成")};
                _ ->
                    {false, ?T("任务不存在")}
            end;
        _ ->
            {false, ?T("奖励已通过邮件发放，请重新登录")}
    end.
check_activate(Role = #role{m_hallows = #m_hallows{look_quest_list = QuestList}}, HId) ->
    Fun = fun(QId) ->
        case lists:keyfind(QId, #quest.id, QuestList) of
            #quest{finish = ?quest_status_reward} -> true;
            _ -> false
        end
    end,
    case lists:all(Fun, hallows_data:look_type_quest(HId)) of
        true ->
            case activate(Role, HId) of
                {ok, NRole} ->
                    NRole;
                _ ->
                    Role
            end;
        _ -> Role
    end.

%% 手动解锁幻化
-spec unlock(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
unlock(Role, LookId) ->
    case hallows_data:get_look(LookId) of
        #hallows_look_data{is_item = ?hallows_look_open_item, loss = LossCfg} ->
            Loss = format:val_to_loss(LossCfg, hallows_look_unlock),
            case role_gain:do(Role, Loss) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    {ok, NRole} = activate(Role1, LookId),
                    log:log_gain(Loss, Role, NRole, ?LS("解锁神器幻化"), util:fbin("id:~w", [LookId])),
                    {ok, NRole}
            end;
        _ ->
            {false, ?T("无法使用该方法解锁")}
    end.

%% 穿戴幻化神器
-spec dress(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {false, binary()} | {ok, #role{}}.
dress(Role, LookId, HallowsId, 1) -> %% 穿戴
    case get_look(Role, LookId) of
        false -> {false, ?T("该幻化不存在")};
        #hallows_looks{eqm_hallows = OldHallowsId} ->
            case hallows:get_hallows(Role, HallowsId) of
                false ->
                    {false, ?T("圣器不存在")};
                #hallows{look_id = OldLookId} ->
                    Role1 = replace_look(Role, OldLookId, 0),
                    Role2 = replace_hallows(Role1, OldHallowsId, 0),
                    Role3 = replace_look(Role2, LookId, HallowsId),
                    NRole = replace_hallows(Role3, HallowsId, LookId),
                    {ok, NRole}
            end
    end;
dress(Role, LookId, _, 2) -> %% 脱下
    case get_look(Role, LookId) of
        false -> {false, ?T("该幻化不存在")};
        #hallows_looks{eqm_hallows = OldHallowsId} ->
            Role1 = replace_look(Role, LookId, 0),
            NRole = replace_hallows(Role1, OldHallowsId, 0),
            {ok, NRole}
    end;
dress(_, _, _, _) ->
    {fales, ?T("没有这种操作哟")}.

%% 替换幻化绑定的神器ID
replace_look(Role, 0, _) -> Role;
replace_look(Role = #role{m_hallows = MHallows = #m_hallows{look_list = LookList}}, LookId, NewHallowsId) ->
    case get_look(Role, LookId) of
        Look = #hallows_looks{} ->
            NewLook = Look#hallows_looks{eqm_hallows = NewHallowsId},
            NewLookList = lists:keyreplace(LookId, #hallows_looks.id, LookList, NewLook),
            NRole = Role#role{m_hallows = MHallows#m_hallows{look_list = NewLookList}},
            push_base(NRole, LookId),
            NRole;
        _ ->
            Role
    end.

%% 替换神器绑定的幻化ID
replace_hallows(Role, 0, _) -> Role;
replace_hallows(Role = #role{m_hallows = MHallows = #m_hallows{hallows_list = HallowsList}}, HallowsId, LookId) ->
    case hallows:get_hallows(Role, HallowsId) of
        Hallows = #hallows{} ->
            NewHallows = Hallows#hallows{look_id = LookId},
            NewHallowsList = lists:keyreplace(HallowsId, #hallows.id, HallowsList, NewHallows),
            NRole = Role#role{m_hallows = MHallows#m_hallows{hallows_list = NewHallowsList}},
            hallows:push_base(NRole, HallowsId),
            NRole;
        _ ->
            Role
    end.

%% 计算幻化加成的属性
-spec calc_look_attr(#role{} | list()) -> list().
calc_look_attr(#role{m_hallows = #m_hallows{look_list = LookList}}) ->
    calc_look_attr(LookList, []);
calc_look_attr(LookIdList) when is_list(LookIdList)->
    calc_look_attr(LookIdList, []).
calc_look_attr([], Attr) -> Attr;
calc_look_attr([#hallows_looks{id = Id} | Other], Attr) ->
    LooksAttr = hallows_data:get_look_attr(Id),
    NewAttr = item_lib:merge(LooksAttr, Attr),
    calc_look_attr(Other, NewAttr);
calc_look_attr([Id | Other], Attr) when is_integer(Id) ->
    LooksAttr = hallows_data:get_look_attr(Id),
    NewAttr = item_lib:merge(LooksAttr, Attr),
    calc_look_attr(Other, NewAttr).

%% @doc 获取幻化ID
-spec get_look_id(#role{}) -> list().
get_look_id(#role{m_hallows = #m_hallows{look_list = List}}) ->
    [Id || #hallows_looks{id = Id} <- List];
get_look_id(#role_robot{m_hallows = #m_hallows{look_list = List}}) ->
    [Id || #hallows_looks{id = Id} <- List].

%% 当神器没有全部激活时，则不推激活面板
is_push(#role{lev = RLev, m_hallows = #m_hallows{hallows_list = List}}) ->
    length(List) >= ?hallows_num andalso RLev >= hallows_data:get_const(illusion_open).

login_check_activate(Role) ->
    HId = 2,   %% 因删除任务导致需要提前检查是否激活神器的ID
    case get_look(Role, HId) of
        #hallows_looks{} ->
            Role;
        _ ->
            NRole = check_activate(Role, HId),
            NRole
    end.

compensate(Role = #role{m_hallows = #m_hallows{look_quest_list = QuestList}}, OldQuestList) ->
    FinishNum = length([QId || #quest{id = QId, finish = ?quest_status_true} <- OldQuestList, not lists:keymember(QId, #quest.id, QuestList)]),  %% 删除的任务已完成，则补偿
    case FinishNum =/= 0 of
        true ->
            {ok, RoleT} = mail:add(Role, {?T("神器任务奖励发放"), ?T("亲爱的冒险者，由于本次神器任务调整，您有部分奖励未领取，特通过邮件发放，请查收！"), [{?assets_gold, min(100, 50 * FinishNum)}], [], ?T("神器幻化任务补进度"), ?day_s + date:unixtime()}),
            RoleT;
        _ -> Role
    end.