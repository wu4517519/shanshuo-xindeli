%%----------------------------------------------------
%% 任务系统
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(quest).
-export([
        login/1
        ,ready/1
        ,set_check_timer/1
        ,time_check/2
        ,lev_up/2
        ,accept/2
        ,force_accept/2
        ,callback_accept/3
        ,callback_accept/4
        ,callback_commit/3
        ,finish/2
        ,commit/2
        ,force_commit/2
        ,giveup/2
        ,flush/2
        ,async_flush/2
        ,zero_flush/1
        ,five_flush/2
        ,load_quest/4
        ,load_progress/5
        ,accept_handle/4
        ,commit_handle/5
        ,commit_no_reward/2
        ,init/0
        ,del_quest/2
        ,apply_del_quest/2
        ,list/1
        ,accept_dungeon/2
    ]
).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("trigger.hrl").
-include("gain.hrl").
-include("condition.hrl").
-include("unit.hrl").
-include("pos.hrl").
-include("item.hrl").
-include("log.hrl").
-include("holiday_lanterm.hrl").

-type accept_steps() :: condition | loss | accept | fire.
-type commit_steps() :: reward | finish | del_quest | flush | fire | special_fire.
-export_type([accept_steps/0, commit_steps/0]).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 初始化
init() -> #m_quest{}.

%% @doc 登录时回调
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Role1 = #role{m_quest = #m_quest{quest = Quests}} = quest_revise:do(Role), % 修正任务
    {_Tid, Role2} = role_trigger:add(#trigger{label = evt_levup, m = quest, f = lev_up, a = []}, Role1),
    {NewQuests, NewRole = #role{m_quest = Mquest}} = load_quest(Quests, [], quest, Role2), % 给所有未完成的任务加载进度(只加载未完成的进度)
    set_check_timer(NewQuests),
    {ok, NewRole#role{m_quest = Mquest#m_quest{quest = NewQuests}}}.

%% @doc 角色准备好
-spec ready(#role{}) -> {ok, #role{}}.
ready(Role) ->
    {ok, NRole} = quest_revise:check_finish(Role),
    {ok, flush(NRole, not_push)}.

%% @doc 任务列表，包括：已接、已完成、已提交
list(Role = #role{m_quest = #m_quest{quest = Quests}}) ->
    DailyFinL = get_finished(Role, ?quest_daily),
    Quests ++ [#quest{id = Id, finish = ?quest_status_reward} || Id <- DailyFinL].

%% 重置检测时间
reset_check_timer(Quests) ->
    erase(quest_check_timer),
    set_check_timer(Quests).

%% @doc 设置检测时间
-spec set_check_timer(_) -> ok.
set_check_timer([I | T]) ->
    set_check_timer(I),
    set_check_timer(T);
set_check_timer(#quest{end_time = EndT}) -> set_check_timer(EndT);
set_check_timer(T) when is_integer(T) ->
    Now = date:unixtime(),
    case T > Now of
        true ->
            NextT = min(864000, (T - Now)),
            case get(quest_check_timer) of
                undefined ->
                    Ref = erlang:send_after(NextT * 1000, self(), {apply_async, {?MODULE, time_check, [T]}}),
                    put(quest_check_timer, {T, Ref});
                {OldT, OldRef} when OldT > T ->
                    catch erlang:cancel_timer(OldRef),
                    Ref = erlang:send_after(NextT * 1000, self(), {apply_async, {?MODULE, time_check, [T]}}),
                    put(quest_check_timer, {T, Ref});
                _ -> skip
            end;
        _ -> skip
    end;
set_check_timer(_T) ->
    ok.

%% @doc 任务时间检查
time_check(Role = #role{m_quest = #m_quest{quest = Quests}}, T) ->
    case get(quest_check_timer) of
        {T, _Ref} ->
            erase(quest_check_timer),
            NRole = del_overdue(Quests, date:unixtime(), Role),
            {ok, flush(NRole, push)};
        _ ->
            ok
    end.
del_overdue([], _Now, Role) -> Role;
del_overdue([I | T], Now, Role) ->
    NRole = del_overdue(I, Now, Role),
    del_overdue(T, Now, NRole);
del_overdue(Q = #quest{end_time = EndT}, Now, Role) when EndT > 0 andalso Now >= EndT ->
    del_quest(Q, Role);
del_overdue(_Q, _Now, Role) -> Role.

%% @doc 角色升级
-spec lev_up(tuple(), #role{}) -> {ok, #role{}}.
lev_up(Evt, Role) ->
    Role1 = feat:level_up(Evt, Role),
    Role2 = room_feat:level_up(Evt, Role1),
    {ok, flush(Role2, push)}.

%% @doc 自动接受任务
-spec auto_accept(Ids, Role) -> {ok, Role} | {false, Reason} | false when
      Ids :: [pos_integer()] | pos_integer(),
      Role :: #role{},
      Reason :: string().

auto_accept(Id, Role) when is_integer(Id) ->
    case quest_data:get(Id) of
        QuestData = #quest_data{auto_accept = ?true} ->
            accept_handle([condition, loss, accept, fire], Role, QuestData, Id);
        #quest_data{} ->
            {false, <<>>};
        Reason ->
            ?ERR("任务[~w]在可接列表中，却无法找到该任务的配置数据: ~w", [Id, Reason]),
            {false, Reason}
    end;
auto_accept([], Role) ->
    case erase(accept_quest) of
        Temp when is_list(Temp) ->
            role:pack_send(Role, 10403, {Temp}),
            ok;
        _ -> skip
    end,
    {ok, Role};
auto_accept([Id | T], Role) ->
    case auto_accept(Id, Role) of
        {ok, NRole} ->
%%            role:pack_send(NRole, 10402, {1, <<>>, Id}),
            auto_accept(T, NRole);
        {false, _Reason} ->
            %% role:link_send(Role, 10402, {0, Reason, Id}),
            auto_accept(T, Role)
    end.

%% @doc 接受任务
accept(Role, QuestId) ->
    Steps = [condition, loss, accept, fire],
    accept(Role, QuestId, Steps, []).

-spec accept(#role{}, QuestId :: pos_integer(), Steps :: [], Args :: []) -> {ok, #role{}} | {false, Reason :: binary()}.
accept(Role = #role{m_quest = #m_quest{acceptable = Acceptable}}, QuestId, Steps, Args) ->
    case quest_data:get(QuestId) of
        QuestData = #quest_data{auto_accept = AutoAccept} ->
            case lists:member(QuestId, Acceptable) of
                false when AutoAccept =:= ?true ->
                    {false, <<>>};
                false ->
                    {false, ?T("此任务不在可接任务列表中")};
                true ->
                    Result = accept_handle(Steps, Role, QuestData, Args),
                    case erase(accept_quest) of
                        Temp when is_list(Temp) ->
                            role:pack_send(Role, 10403, {Temp}),
                            ok;
                        _ -> skip
                    end,
                    Result
            end;
        {false, Reason} ->
            ?ERR("任务[~w]在可接列表中，却无法找到该任务的配置数据: ~w", [QuestId, Reason]),
            {false, ?T("此任务不存在")}
    end.

%% @doc 回调接受任务
callback_accept(Role, QuestId, Steps) ->
    callback_accept(Role, QuestId, Steps, []).

-spec callback_accept(Role, QuestId, Steps, Args) -> ok | {ok, Role} when
      Role :: #role{},
      QuestId :: pos_integer(),
      Steps :: accept_steps(),
      Args :: list().
callback_accept(Role, QuestId, Steps, Args) ->
    case accept(Role, QuestId, Steps, Args) of
        Rtn = {ok, _NewRole} ->
            Rtn;
        {false, _Err} ->
            ok
    end.

%% @doc 强行接受任务
-spec force_accept(QuestId::pos_integer(), #role{}) -> {ok, #role{}} | {false, Reason::binary()}.
force_accept(QuestId, Role = #role{m_quest = #m_quest{acceptable = Acceptable}}) ->
    case lists:member(QuestId, Acceptable) of
        false -> {false, ?T("此任务不在可接任务列表中")};
        true ->
            case quest_data:get(QuestId) of
                {false, Reason} ->
                    ?ERR("任务[~w]在可接列表中，却无法找到该任务的配置数据: ~w", [QuestId, Reason]),
                    {false, ?T("此任务不存在")};
                QuestData ->
                    accept_handle([accept, fire], Role, QuestData, QuestId)
            end
    end.

%% 接受任务操作
-spec accept_handle([atom()], #role{}, #quest_data{}, Args :: list() | term()) ->
    {ok, #role{}} | {false, Reason::binary()}.
accept_handle([], Role, _QuestData, _Args) -> {ok, Role};
accept_handle([Label | T], Role, QuestData, Args) ->
    case accept_handle(Label, Role, QuestData, Args) of
        {ok, NRole} ->
            accept_handle(T, NRole, QuestData, Args);
        {ok, NRole, NewQuestData} ->
            accept_handle(T, NRole, NewQuestData, Args);
        {false, Reason} ->
            {false, Reason}
    end;
accept_handle(condition, Role, #quest_data{condition = Cond}, _Args) -> % 检查角色接受条件
    case role_cond:check(Cond, Role) of
        {false, #condition{msg = <<>>}} -> {false, ?T("不满足接受任务条件")};
        {false, #condition{msg = Msg}} -> {false, Msg};
        true -> {ok, Role}
    end;
accept_handle(loss, Role, #quest_data{accept_rewards = Rewards}, _Args) ->
    case role_gain:do(Role, Rewards) of
        {ok, NRole} -> {ok, NRole};
        {false, #loss{msg = Msg}} -> {false, Msg};
        _Err ->
            {false, ?T("扣除道具失败，无法接受任务")}
    end;
accept_handle(accept, Role = #role{}, QuestData = #quest_data{id = QuestId, progress = Progress, pre_quest = PreQ, val_from_prev = ValFromPrev}, Args) ->
    Progress0 = get_val_from_prev(ValFromPrev, Progress, quest_data:get(PreQ)),
    case dispatch_accept(QuestData#quest_data{progress = Progress0}, Role, Args) of
        {NewQuest = #quest{}, NewRole = #role{}} ->
            case get(accept_quest) of
                L when is_list(L) ->
                    put(accept_quest, [NewQuest | L]);
                _ -> put(accept_quest, [NewQuest])
            end,
            log:save(task, {NewRole, ?log_quest_op_accept, QuestId}),
            {ok, NewRole};
        {false, Msg} -> {false, Msg};
        _ -> {false, ?T("接受任务失败")}
    end;
accept_handle(fire, Role, #quest_data{id = QuestId}, _Args) ->
    {ok, role_trigger:fire(#evt_accept_quest{id = QuestId}, Role)};
accept_handle(_Label, _Role, _QuestData, _Args) ->
    ?ERR("没有相关处理标签:~w", [_Label]),
    {false, ?T("接受任务失败")}.

%% @doc 直接完成任务
-spec finish(QuestId::pos_integer(), #role{}) -> {ok, #role{}} | {false, Reason::binary()}.
finish(QuestId, Role = #role{m_quest = Mquest = #m_quest{quest = Quests}}) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        false -> {false, ?T("你并未接受此任务，无法完成")};
        Quest = #quest{finish = ?false, progress = Progress} ->
            NewQuest = Quest#quest{finish = ?true, progress = [Prog#quest_progress{finish = ?true, value = TarVal} || Prog = #quest_progress{target_val = TarVal} <- Progress]},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            NRole = Role#role{m_quest = Mquest#m_quest{quest = NewQuests}},
            role:pack_send(NRole, 10409, {[NewQuest]}),
            {ok, role_trigger:fire(#evt_finish_quest{id = QuestId}, NRole)};
        _ ->
            {false, ?T("此任务已完成")}
    end.

%% @doc 提交任务
-spec commit(Role, QuestId, Steps, Args) -> {ok, NewRole} | {false, Reason} when
        Role :: #role{}, NewRole :: #role{},
        QuestId :: pos_integer(),
        Steps :: commit_steps(),
        Args :: [],
        Reason :: binary().

commit(Role = #role{m_quest = #m_quest{quest = Quests}}, QuestId, Steps, Args) ->
    case quest_data:get(QuestId) of
        QuestData = #quest_data{} ->
            case lists:keyfind(QuestId, #quest.id, Quests) of
                false -> {false, ?T("你并未接受此任务，无法提交")};
                #quest{finish = ?false} ->
                    %% ?DEBUG("[~ts] 提交任务[QuestId:~w]", [Role#role.name, QuestId]),
                    {false, ?T("此任务未完成，无法提交")};
                Quest = #quest{} ->
                    commit_handle(Steps, Role, Quest, QuestData, Args)
            end;
        _False ->
            ?ERR("任务[~w]无法找到配置数据: ~w", [QuestId, _False]),
            {false, ?T("此任务不存在")}
    end.

commit(Role = #role{}, QuestId) ->
    Steps = [reward, finish, del_quest, fire, special_fire, flush],
    commit(Role, QuestId, Steps, []).

%% @doc 回调提交任务
callback_commit(Role = #role{}, QuestId, Steps) ->
    callback_commit(Role, QuestId, Steps, []).

callback_commit(Role = #role{}, QuestId, Steps, Args) ->
    case commit(Role, QuestId, Steps, Args) of
        Rtn = {ok, _NewRole} ->
            Rtn;
        {false, _Err} ->
            ?ERR("[~ts]回调提交任务[QuestId:~w]失败[~w]", [Role#role.name, QuestId, _Err]),
            ok
    end.

%% @doc 强行提交任务 不管是否完成 不校验距离
-spec force_commit(QuestId::pos_integer(), #role{}) -> {ok, #role{}} | {false, Reason::binary()}.
force_commit(QuestId, Role = #role{m_quest = #m_quest{}}) ->
    Steps = [reward, finish, del_quest, flush, fire, special_fire],
    commit(Steps, Role, QuestId, []).

%% @doc 强行提交任务 不管是否完成 不校验距离
-spec commit_no_reward(QuestId::pos_integer(), #role{}) -> {ok, #role{}} | {false, Reason::binary()}.
commit_no_reward({R, P, Z}, QuestId) ->
    role:apply(async, {R, P, Z}, {?MODULE, commit_no_reward, [QuestId]});
commit_no_reward(Role = #role{}, QuestId) ->
    Steps = [finish, del_quest, flush, fire, special_fire],
    commit(Steps, Role, QuestId, []).

%% @doc 放弃任务
-spec giveup(QuestId::pos_integer(), #role{}) -> {ok, #role{}} | {false, Reason::binary()}.
giveup(Role = #role{m_quest = #m_quest{quest = Quests}}, QuestId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        false ->
            {false, ?T("你并未接受此任务，无法放弃")};
        Quest ->
            case quest_data:get(QuestId) of
                QuestData = #quest_data{can_giveup = ?true} ->
                    commit_handle([finish, del_quest, flush, giveup_fire], Role, Quest, QuestData, []);
                _ ->
                    {false, ?T("此任务不能放弃")}
            end
    end.

%% @doc 提交处理操作 减少镶嵌层
-spec commit_handle([atom()], #role{}, #quest{}, #quest_data{}, Args :: []) -> {ok, #role{}} | {false, Reason::binary()}.
commit_handle([], Role, _Quest, _QuestData, _Args) ->
    {ok, Role};
commit_handle([Label | T], Role, Quest, QuestData, Args) ->
    case commit_handle(Label, Role, Quest, QuestData, Args) of
        {ok, NRole} ->
            commit_handle(T, NRole, Quest, QuestData, Args);
        {false, Reason} ->
            {false, Reason}
    end;
commit_handle(reward, Role, _Quest, #quest_data{id = QuestId, commit_rewards = RewardsCfg}, _Args) ->
    Rewards = format:val_to_gain(RewardsCfg, make_quest),
    case role_gain:do_notice(Role, Rewards, #gain_loss_opts{type = ?gain_notice_text}) of
        {ok, NRole} ->
            log:log_gain(Rewards, Role, NRole, ?log_quest_commit, util:fbin("提交任务:~w", [QuestId])),
            log:save(task, {NRole, ?log_quest_op_commit, QuestId}),
            {ok, NRole};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, Msg} ->
            {false, Msg};
        False ->
            ?ERR("[~ts]提交任务[~w]错误[~w]", [Role#role.name, QuestId, False]),
            {false, ""}
    end;
%% 记录完成一个任务
commit_handle(finish, Role, _Quest, QuestData, Args) ->
    NewRole = commit_finish(Role, QuestData, Args),
    {ok, NewRole};
commit_handle(del_quest, Role, Quest, _QuestData, _Args) ->
    {ok, del_quest(Quest, Role)};
commit_handle(flush, Role, _Quest, _QuestData, _Args) ->
    {ok, flush(Role, push)};
commit_handle(fire, Role, #quest{id = QuestId, type = Type}, _QuestData, _Args) ->
    {ok, role_trigger:fire(#evt_commit_quest{id = QuestId, type = Type}, Role)};
commit_handle(special_fire, Role, #quest{}, #quest_data{}, _Args) ->
    %% 特殊触发事件, 用于判定触发,无需增加触发器监听
    {ok, Role};
commit_handle(giveup_fire, Role, #quest{id = QuestId}, _QuestData, _Args) ->
    NRole = role_trigger:fire(#evt_giveup_quest{id = QuestId}, Role),
    log:save(task, {NRole, ?log_quest_op_giveup, QuestId}),
    {ok, NRole};
commit_handle(Label, Role, _Quest, _QuestData, _Args) ->
    ?ERR("[~ts]没有相关处理标签[Label:~w]", [Role#role.name, Label]),
    {false, ?T("处理任务失败")}.

%% @doc 0点任务更新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{m_quest = Mquest = #m_quest{quest = Quests}, pid = Pid}) ->
    NewQuests = do_zero_flush(Quests, []),
    NRole = Role#role{m_quest = Mquest#m_quest{quest = NewQuests}},
    role:apply(async, Pid, {?MODULE, async_flush, [force_push]}),
    NRole.
do_zero_flush([], Quests) ->
    lists:reverse(Quests);
do_zero_flush([Q | T], Quests) ->
    do_zero_flush(T, [Q | Quests]).

%% @doc 5点任务更新
-spec five_flush(#role{}, Flag :: term()) -> #role{}.
five_flush(Role = #role{pid = Pid}, Flag) ->
    NewRole = five_flush_daily(Role, Flag),
    role:apply(async, Pid, {?MODULE, async_flush, [force_push]}),
    NewRole.

%% @doc 回调刷新任务面板
async_flush(Role = #role{}, PushOpts) ->
    NewRole = flush(Role, PushOpts),
    {ok, NewRole};
async_flush(_Role, _PushOpts) ->
    ok.

%% @doc 刷新任务面板
-spec flush(#role{}, not_push | push | force_push) -> #role{}.
flush(Role = #role{}, not_push) ->
    AcceptRole = #role{m_quest = #m_quest{acceptable = NewAcceptable}} = quest_filter:accept_list(Role),
    case auto_accept(NewAcceptable, AcceptRole) of
        false ->
            AcceptRole;
        {ok, NewRole} ->
            NewRole;
        {false, _Reason} ->
            AcceptRole
    end;
flush(Role = #role{}, force_push) ->
    AcceptRole = #role{m_quest = #m_quest{acceptable = NewAcceptable}} = quest_filter:accept_list(Role),
    case auto_accept(NewAcceptable, AcceptRole) of
        false ->
            AcceptRole;
        {ok, NewRole} ->
            NewRole;
        {false, _Reason} ->
            AcceptRole
    end;
flush(Role = #role{m_quest = #m_quest{acceptable = _OldAcceptable}}, push) ->
    AcceptRole = #role{m_quest = #m_quest{acceptable = NewAcceptable}} = quest_filter:accept_list(Role),
    case auto_accept(NewAcceptable, AcceptRole) of
        false ->
            AcceptRole;
        {ok, NewRole} ->
            NewRole;
        {false, _Reason} ->
            AcceptRole
    end.

%% @doc 登录时加载任务
-spec load_quest([#quest{}], [#quest{}], Label :: quest | feat | atom(), #role{}) -> {[#quest{}], #role{}}.
load_quest([], Quests, _Label, Role) ->
    {Quests, Role};
%% 已完成的任务不需要再加载进度
load_quest([Q = #quest{finish = ?true, id = Qid, progress = Progress} | T], Quests, Label, Role) -> % 重载职业任务进度
    {NewProgress, NewRole} = load_progress(Progress, Label, Qid, [], Role),
    case [Tmp || Tmp = #quest_progress{finish = ?false} <- NewProgress] of
        [] ->
            load_quest(T, [Q#quest{progress = NewProgress} | Quests], Label, NewRole);
        _ ->
            load_quest(T, [Q#quest{progress = NewProgress, finish = ?false} | Quests], Label, NewRole)
    end;
load_quest([Q = #quest{id = Qid, progress = Progress} | T], Quests, Label, Role) ->
    {NewProgress, NewRole} = load_progress(Progress, Label, Qid, [], Role),
    load_quest(T, [Q#quest{progress = NewProgress} | Quests], Label, NewRole).

%% @doc 加载任务进度
-spec load_progress(Progress, TypeLabel, QuestData, NewProgress, NewRole) -> {NewProgress, NewRole} when
      Progress :: [#quest_progress{}],
      NewProgress :: [#quest_progress{}],
      TypeLabel:: quest | atom(),
      QuestData :: pos_integer() | #quest_data{},
      NewProgress :: #role{}.

load_progress([], _TypeLabel, _Qid, [], Role) ->
    {[], Role};
load_progress([], _TypeLabel, _Qid, Progress, Role) ->
    {lists:reverse(Progress), Role};
load_progress([P = #quest_progress{finish = ?false, id = Id, label = Label, target = Target, param = Param} | T], TypeLabel, Qid, Progress, Role) -> % 主支任务
    {Tid, NewRole} = role_trigger:add(#trigger{label = Label, m = quest_progress, f = event, a = [TypeLabel, Qid, Id, Target, Param]}, Role),
    load_progress(T, TypeLabel, Qid, [P#quest_progress{trigger = Tid} | Progress], NewRole);
load_progress([P | T], TypeLabel, Qid, Progress, Role) -> %% 已完成进度 不用注册监听事件
    NewRole = quest_progress:monitor_quest_prog(TypeLabel, P, Qid, Role),
    load_progress(T, TypeLabel, Qid, [P#quest_progress{trigger = undefined} | Progress], NewRole).

%% @doc 回调删除任务
apply_del_quest(Role, []) -> {ok, Role};
apply_del_quest(Role, [Id | Rest]) ->
    NewRole = del_quest(Id, Role),
    apply_del_quest(NewRole, Rest).

%% @doc 通关剧情副本接受任务
-spec accept_dungeon(#role{}, DunId :: integer()) -> #role{}.
accept_dungeon(Role, DunId) ->
    case quest_data:dungeon_quest(DunId) of
        List = [_ | _]->
            do_accept_dungeon(Role, List);
        _ -> Role
    end.
do_accept_dungeon(Role, []) ->
    case erase(accept_quest) of
        Temp when is_list(Temp) ->
            role:pack_send(Role, 10403, {Temp}),
            ok;
        _ -> skip
    end,
    Role;
do_accept_dungeon(Role, [QuestId | Rest]) ->
    NewRole =
        case quest_data:get(QuestId) of
            QuestData = #quest_data{} ->
                case accept_handle([condition, accept, fire], Role, QuestData, QuestId) of
                    {ok, NRole} -> NRole;
                    {false, Msg} ->
                        ?ERR("[~ts]接受通关剧情副本开启的任务失败[QuestId:~w]:~w", [Role#role.name, QuestId, Msg]),
                        Role
                end;
            _ ->
                ?ERR("[~ts]接受通关剧情副本开启的任务失败，没有任务数据[QuestId:~w]", [Role#role.name, QuestId]),
                Role
        end,
    do_accept_dungeon(NewRole, Rest).

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 删除任务
-spec del_quest(integer() | #quest{}, #role{}) -> #role{}.
del_quest(Id, Role = #role{m_quest = #m_quest{quest = Quests}}) when is_integer(Id) ->
    case lists:keyfind(Id, #quest.id, Quests) of
        false -> Role;
        Quest -> del_quest(Quest, Role)
    end;
del_quest(Quest = #quest{id = Id, progress = Progress}, Role = #role{m_quest = Mquest = #m_quest{quest = Quests}}) ->
    %% 删除未完成已注册的触发器
    Role1 = drama_quest:remove_task_unit(Role, Progress),
    Role2 = drama_quest:remove_extra_unit(Role1, Quest),
    Tids = [Tid || #quest_progress{trigger = Tid, finish = ?false} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role2),
    push_del_quest(Role, Quest),
    NewQuests = lists:keydelete(Id, #quest.id, Quests),
    reset_check_timer(NewQuests),
    NewRole#role{m_quest = Mquest#m_quest{quest = NewQuests}}.

%% @doc 对接受任务流程（accept_handle/4）中的accept操作进行分类处理
dispatch_accept(QuestData = #quest_data{id = QuestId, type = Type, progress = Progress, start_time = ST, end_time = ET, extra = Extra}, Role = #role{m_quest = Mquest = #m_quest{quest = Quests, acceptable = Acceptable}}, _Args) ->
    Progress0 = quest_prog_init:do(Role, Progress, QuestId),
    {NewProgress, LoadRole} = load_progress(Progress0, quest, QuestId, [], Role),
    ProgRole = drama_quest:create_task_unit(LoadRole, QuestId, NewProgress),
    UnitRole = drama_quest:create_extra_unit(Extra, QuestData, ProgRole),
    Finish = case [false || #quest_progress{finish = ?false} <- NewProgress] of
        [] -> ?true;
        _ -> ?false
    end,
    {_, EndT} = date:parse_time(ST, ET),
    NQuest = #quest{id = QuestId, finish = Finish, type = Type, progress = NewProgress, end_time = EndT},
    set_check_timer(EndT),
    NewQuests = [NQuest | Quests],
    NewAcceptable = lists:delete(QuestId, Acceptable),
    NewRole = UnitRole#role{m_quest = Mquest#m_quest{quest = NewQuests, acceptable = NewAcceptable}},
    {NQuest, NewRole}.

%% @doc 提交任务时，记录一个完成任务
commit_finish(Role = #role{m_quest = Mquest = #m_quest{finished = Finished}}, #quest_data{type = ?quest_main, id = QuestId}, _Args) ->
    Role#role{m_quest = Mquest#m_quest{finished = [QuestId | Finished]}};
commit_finish(Role = #role{m_quest = Mquest = #m_quest{finished = Finished}}, #quest_data{type = ?quest_side, id = QuestId}, _Args) ->
    Role#role{m_quest = Mquest#m_quest{finished = [QuestId | Finished]}};
commit_finish(Role = #role{m_quest = Mquest = #m_quest{daily_finished = DayFinished}}, #quest_data{type = ?quest_daily, id = QuestId}, _Args) ->
    Role#role{m_quest = Mquest#m_quest{daily_finished = [QuestId | DayFinished]}};
commit_finish(Role = #role{}, _QuestData, _Args) ->
    Role.

%% @doc 5点重置日常任务
five_flush_daily(Role = #role{m_quest = MQuest = #m_quest{quest = Quests}}, login) -> % 登录的时候，只能删除任务，不能删除事件
    NewQuests = [Q || Q = #quest{type = Type} <- Quests, Type =/= ?quest_daily],
    Role#role{m_quest = MQuest#m_quest{daily_finished = [], quest = NewQuests}};
five_flush_daily(Role = #role{m_quest = #m_quest{quest = Quests}}, _Flag) ->
    DelDailyL = [Q || Q = #quest{type = ?quest_daily} <- Quests],
    {ok, DelRole = #role{m_quest = MQuest}} = apply_del_quest(Role, DelDailyL),
    DelRole#role{m_quest = MQuest#m_quest{daily_finished = []}}.

%% @doc 指定类型的已完成的任务列表
get_finished(#role{m_quest = #m_quest{daily_finished = DayFinished, finished = Finished}}, ?quest_none) ->
    DayFinished ++ Finished;
get_finished(#role{m_quest = #m_quest{finished = Finished, quest = Quest}}, Type = ?quest_main) ->
    get_group_finish(Quest, Finished, Type, []);
get_finished(#role{m_quest = #m_quest{daily_finished = DayFinished}}, ?quest_daily) ->
    DayFinished;
get_finished(_Role, _Type) ->
    [].

%% @doc 获取正在进行的任务中，同组的已完成任务
get_group_finish([], _Finished, _Type, Acc) ->
    Acc;
get_group_finish([#quest{type = Type, id = Id} | Rest], Finished, Type, Acc) ->
    Layer = get_type_layer(Type),
    NewAcc =
        case quest_data:get(Id) of
            #quest_data{layer = Layer, group = Group} ->
                GroupL = quest_data:group(Group),
                L = [QId || QId <- GroupL, lists:member(QId, Finished)],
                L ++ Acc;
            _ ->
                Acc
        end,
    get_group_finish(Rest, Finished, Type, NewAcc);
get_group_finish([_Q | Rest], Finished, Type, Acc) ->
    get_group_finish(Rest, Finished, Type, Acc).

%% 获取继承前置任务的目标值
get_val_from_prev(?true, Progs, #quest_data{progress = PreProgs}) when length(Progs) =:= length(PreProgs) ->
    do_get_val_from_prev(Progs, PreProgs, []);
get_val_from_prev(_ValFromPrev, Progs, _) ->
    Progs.
do_get_val_from_prev([], [], Progs) ->
    lists:reverse(Progs);
do_get_val_from_prev([Prog | T1], [#quest_progress{target_val = TarVal} | T2], Progs) ->
    do_get_val_from_prev(T1, T2, [Prog#quest_progress{value = TarVal} | Progs]).

%% @doc 推送删除任务Id
push_del_quest(_Role, #quest{type = ?quest_daily}) ->
    ok;
push_del_quest(Role = #role{m_quest = #m_quest{finished = Finished}}, #quest{id = Id}) ->
    case quest_data:get(Id) of
        #quest_data{layer = ?quest_layer_main_2} ->
            ok;
        #quest_data{layer = ?quest_layer_main_1, group = Group} ->
            GroupL = quest_data:group(Group),
            DelIds = [QId || QId <- GroupL, lists:member(QId, Finished)],
            role:pack_send(Role, 10408, {DelIds}),
            ok;
        _ ->
            role:pack_send(Role, 10408, {[Id]}),
            ok
    end,
    ok.

%% @doc 获取类型层级
get_type_layer(?quest_main) ->
    ?quest_layer_main_1;
get_type_layer(Type) ->
    ?ERR("未处理的类型层级Type:~w", [Type]),
    0.
