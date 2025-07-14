%%----------------------------------------------------
%% 可接任务过滤模块
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(quest_filter).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").

%% Types
%% 检验标签，这里只是定义该数据类型，不保证已列出全部label，请double check check_cond/3
-type check_label() :: career | lev | accepted | pre_quest | accept_cond | time | week | srv.

%% APIs
-export([
         accept_list/1
         , check/2
         , check/3
        ]).

%%--------------------------------------
%% APIs
%%--------------------------------------

%% @doc 查找所有可接任务列表
-spec accept_list(#role{}) -> #role{}.
accept_list(Role = #role{lev = Lev, m_quest = MQuest = #m_quest{finished = Finished, daily_finished = DayFinished, quest = Quests}}) ->
    L = lev_list(Lev, []),
    DoingL = [Id || #quest{id = Id} <- Quests],
    L1 = L -- (DayFinished ++ Finished),
    L2 = L1 -- DoingL,
    AcceptList = filter(L2, Role, []),
    Role#role{m_quest = MQuest#m_quest{acceptable = AcceptList}}.

%% @doc 检查过滤
-spec check(#quest_data{} | integer(), #role{}) -> boolean().
-spec check(#quest_data{}, Steps :: check_label(), #role{}) -> boolean().
check(QuestData = #quest_data{}, Role) ->
    check(QuestData, [career, lev, pre_quest, accept_cond, time, week, srv], Role);
check(QuestId, Role) when is_integer(QuestId) ->
    case quest_data:get(QuestId) of
        QuestData = #quest_data{} ->
            check(QuestData, [career, lev, pre_quest, accept_cond, time, week, srv], Role);
        _False ->
            false
    end.
check(QuestData = #quest_data{type = ?quest_main}, Steps, Role) ->
    check_cond(Steps, QuestData, Role);
check(QuestData = #quest_data{type = ?quest_side}, Steps, Role) ->
    check_cond(Steps, QuestData, Role);
check(QuestData = #quest_data{}, Steps, Role) ->
    check_cond(Steps, QuestData, Role);
check(QuestData, _Steps, #role{name = Name}) ->
    ?ERR("[~ts]未知任务数据:~w", [Name, QuestData]),
    false.

%%--------------------------------------
%% 私有函数
%%--------------------------------------

%% 返回相应等级以下所有任务列表
lev_list(0, L) -> L;
lev_list(Lev, L) ->
    L1 = quest_data:lev_list(Lev),
    lev_list(Lev - 1, L1 ++ L).

%% 可接任务列表过滤
%% * 传入时已经过滤等级需求
%% * 需要过滤已接的任务
%% * 如果是链式任务需向前追溯到第一个可接的任务
filter([], _Role, Acceptable) -> Acceptable;
filter([H | T], Role, Acceptable) ->
    case quest_data:get(H) of
        {error, Reason} ->
            ?ERR("不存在任务[~w]的配置数据: ~w", [H, Reason]),
            filter(T, Role, Acceptable);
        QuestData ->
            case check(QuestData, Role) of
                false -> filter(T, Role, Acceptable);
                true -> filter(T, Role, [H | Acceptable])
            end
    end.

%% @doc 检查条件
-spec check_cond(Labels, QuestData, Role) -> boolean() | {false, ErrMsg :: string()} when
      Labels :: check_label(),
      QuestData :: #quest_data{},
      Role :: #role{}.

check_cond([], _QuestData, _Role) -> true;
check_cond([Label | Rest], QuestData, Role) ->
    case check_cond(Label, QuestData, Role) of
        true ->
            check_cond(Rest, QuestData, Role);
        false ->
            false
    end;

%% 检查职业
check_cond(career, #quest_data{career = NeedClasses}, #role{career = RoleClasses}) ->
    RoleClasses =:= NeedClasses orelse NeedClasses =:= 0;

%% 已接任务过滤
check_cond(accepted, #quest_data{id = Id}, #role{m_quest = #m_quest{quest = Quests}}) ->
    lists:keyfind(Id, #quest.id, Quests) =:= false;

%% 前置任务检验 需要完成所有前置任务
check_cond(pre_quest, #quest_data{pre_quest = [0 | PreQuest]}, #role{m_quest = #m_quest{finished = Finished}}) ->
    pre_quest_check(all, PreQuest, Finished);

%% 前置任务检验 完成任意一个前置任务
check_cond(pre_quest, #quest_data{pre_quest = PreQuest = [_ | _]}, #role{m_quest = #m_quest{finished = Finished}}) ->
    pre_quest_check(one, PreQuest, Finished);
check_cond(pre_quest, #quest_data{pre_quest = PreQuest}, #role{m_quest = #m_quest{finished = Finished}}) when is_integer(PreQuest) ->
    pre_quest_check(one, [PreQuest], Finished);
check_cond(pre_quest, _QuestData, _Role) ->
    true;

%% 接受条件检验
check_cond(accept_cond, #quest_data{condition = Conds}, Role) ->
    role_cond:check(Conds, Role) =:= true;

%% 等级检验
check_cond(lev, #quest_data{lev = MinLev, max_lev = MaxLev}, #role{lev = RoleLev}) ->
    RoleLev >= MinLev andalso (RoleLev =< MaxLev orelse MaxLev =:= 0);

%% 任务时效检验
check_cond(time, #quest_data{id = _Id, start_time = ST, end_time = ET}, _Role) ->
    {StartT, EndT} = date:parse_time(ST, ET),
    quest:set_check_timer([StartT, EndT]),
    Now = date:unixtime(),
    Now >= StartT andalso (Now < EndT orelse EndT =:= 0);

%% 日期检验
check_cond(week, #quest_data{weekdays = WeedDays}, _Role) ->
    Week = date:day_of_the_week(date:unixtime()),
    WeedDays =:= [] orelse lists:member(Week, WeedDays);

%% 本服是否能开放此任务
check_cond(srv, Data, Role) ->
    check_srv(Role, Data);

check_cond(_Label, _QuestData, _Role) ->
    ?ERR("查找不到标签：~w", [_Label]),
    false.

%% 是否至少其中一个任务是完成的?
pre_quest_check(all, [], _Finished) -> true;
pre_quest_check(one, [], _Finished) -> false;
pre_quest_check(one = Label, [H | T], Finished) ->
    case lists:member(H, Finished) of
        true -> true;    %% 完成任意一个
        _ -> pre_quest_check(Label, T, Finished)
    end;
pre_quest_check(all = Label, [H | T], Finished) ->
    case lists:member(H, Finished) of
        false -> false;  %% 要求所有完成 有一个未完成
        _ -> pre_quest_check(Label, T, Finished)
    end.

%% 判断本服是否需要开启
check_srv(_Role, #quest_data{white_list = [], black_list = []}) -> true;
check_srv(#role{platform = P, zone_id = Z}, #quest_data{white_list = WhiteL, black_list = BlackL}) ->
    check_srv(P, Z, WhiteL, white) andalso check_srv(P, Z, BlackL, black).
check_srv(_P, _Z, [], _) -> true;
check_srv(P, Z, L, white) ->
    [1 || {P1, Z1} <- L, P =:= P1, (Z =:= Z1 orelse Z1 =:= 0)] =/= [];
check_srv(P, Z, L, black) ->
    [1 || {P1, Z1} <- L, P =:= P1, (Z =:= Z1 orelse Z1 =:= 0)] =:= [].
