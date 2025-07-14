%%----------------------------------------------------
%% 七天排行玩家数据处理（处理玩家七天任务）
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(days_rank).
-export([
    init/0
    ,login/1
    ,flush/1
    ,push_prog/2
    ,push_info/1
    ,zero_flush/1
    ,reward/2
    ,data_mod/0
]).
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("days_rank.hrl").
-include("gain.hrl").
-include("log.hrl").

%% @doc 初始化
init() -> #m_days_rank{}.

%% @doc 角色登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Role1 = #role{m_days_ranks = MDaysRanks = #m_days_rank{doing = Quests}} = overdue(Role),
    Quests1 = quest_revise:do_list(Role1, days_rank, Quests),
    {NewQuests, NRole = #role{m_days_ranks = #m_days_rank{finish = FinL}}} = quest:load_quest(Quests1, [], days_rank, Role1),
    NewRole = flush(NRole#role{m_days_ranks = MDaysRanks#m_days_rank{doing = NewQuests, finish = FinL}}),
    {ok, NewRole}.

%% @doc 领取奖励
-spec reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
reward(Role = #role{m_days_ranks = #m_days_rank{doing = DoL, finish = FinL}}, Id) ->
    case lists:keyfind(Id, #quest.id, DoL) of
        #quest{finish = ?true} ->
            case (data_mod()):get_quest_rewards(Id) of
                RewardsCfg = [_|_] ->
                    Rewards = format:val_to_gain(RewardsCfg, make_days_rank),
                    case role_gain:do_notice(Role, Rewards, #gain_loss_opts{type = ?gain_notice_show}) of
                        {ok, GainRole = #role{m_days_ranks = MDaysRank = #m_days_rank{doing = DoL1, finish = FinL1}}} ->
                            NewDoL = lists:keydelete(Id, #quest.id, DoL1),
                            FTime = date:unixtime(),
                            NewMDaysRank = MDaysRank#m_days_rank{doing = NewDoL, finish = [{Id, FTime} | FinL1]},
                            NewRole = GainRole#role{m_days_ranks = NewMDaysRank},
                            log:log_gain(Rewards, Role, NewRole, ?log_days_rank, util:fbin("领取成就奖励:~w", [Id])),
                            {ok, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法领取任务奖励")}
                    end;
                _ ->
                    {false, ?T("任务数据不存在")}
            end;
        #quest{finish = ?false} ->
            {false, ?T("该任务未完成，无法领取奖励")};
        false ->
            case lists:keyfind(Id, 1, FinL) of
                false ->
                    {false, ?T("任务不存在")};
                _ ->
                    {false, ?T("奖励已领取")}
            end;
        _ ->
            {false, ?T("任务不存在")}
    end.

%% @doc 0点更新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role) ->
    NRole = overdue(Role),
    NewRole = flush(NRole),
    push_info(NewRole),
    {ok, NewRole}.

%% @doc 推送任务数据
-spec push_prog(#role{}, list()) -> ok.
push_prog(Role, Quests) ->
    role:pack_send(Role, 22702, {Quests}),
    ok.

%% @doc 推送任务数据
-spec push_info(#role{}) -> ok.
push_info(Role = #role{m_days_ranks = #m_days_rank{doing = DoL}}) ->
    role:pack_send(Role, 22703, {DoL}),
    ok.

%% @doc 刷新成就数据
-spec flush(#role{}) -> #role{}.
flush(Role) ->
    Date = date:unixtime(),
    List = days_rank_mgr:list(0),
    List2 = lists:flatten([(data_mod()):get_quest_ids(RankId) || {RankId, EndTime} <- List, EndTime > Date]),
    NRole = calc_can_do(List2, Role),
    NRole.

%% 计算哪些任务可接受
calc_can_do([], Role) ->
    Role;
calc_can_do([Id | T], Role) ->
    NRole = case (data_mod()):get_quest(Id) of
                Data = #quest_data{} ->
                    do_calc_can_do([lev, finish, doing, condition, add], Role, Data);
                _ ->
                    ?ERR("[~ts]没有成就数据:~w", [Role#role.name, Id]),
                    Role
            end,
    calc_can_do(T, NRole).

do_calc_can_do([], Role, _Data) ->
    Role;
do_calc_can_do([Label | T], Role, Data) ->
    case do_calc_can_do(Label, Role, Data) of
        true -> do_calc_can_do(T, Role, Data);
        {ok, NRole} -> do_calc_can_do(T, NRole, Data);
        _ -> Role
    end;
do_calc_can_do(finish, #role{m_days_ranks = #m_days_rank{finish = FinL, overdue = OverL}}, #quest_data{id = Id}) ->
    lists:keyfind(Id, 1, FinL) =:= false andalso lists:member(Id, OverL) =:= false;
do_calc_can_do(doing, #role{m_days_ranks = #m_days_rank{doing = DoL}}, #quest_data{id = Id}) ->
    lists:keyfind(Id, #quest.id, DoL) =:= false;
do_calc_can_do(lev, #role{lev = Lev}, #quest_data{lev = MinLev}) ->
    Lev >= MinLev;
do_calc_can_do(condition, Role, #quest_data{condition = Conds}) ->
    role_cond:check(Conds, Role) =:= true;
do_calc_can_do(
    add,
    Role = #role{m_days_ranks = MDaysRank = #m_days_rank{doing = DoL}},
    #quest_data{id = Id, progress = Progress, end_time = EndT}
) ->
    Progress1 = quest_prog_init:do(Role, Progress, Id),
    Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                 [] -> ?true;
                 _ -> ?false
             end,
    {NewProgress, Role1} = quest:load_progress(Progress1, days_rank, Id, [], Role),
    NewEndT = case EndT > 0 of
                  true -> date:unixtime(zero) + EndT;
                  _ -> 0
              end,
    NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress, end_time = NewEndT},
    NRole = Role1#role{m_days_ranks = MDaysRank#m_days_rank{doing = [NewQuest | DoL]}},
    {ok, NRole}.

%% @doc 过期处理
overdue(Role = #role{m_days_ranks = MDaysRanks = #m_days_rank{doing = Quests, overdue = Overdues}}) ->
    NewQuests = [Quest || Quest = #quest{id = Id, finish = Finish} <- Quests, Finish =:= ?true orelse check_open(Id)],
    AddOverdues = [Quest || Quest = #quest{id = Id, finish = ?false} <- Quests, check_open(Id) =:= false],
    Role#role{m_days_ranks = MDaysRanks#m_days_rank{doing = NewQuests, overdue = Overdues ++ AddOverdues}}.

%% @doc 判断任务是否应该开启
check_open(Id) ->
    RankId = (data_mod()):get_quest_rank_id(Id),
    List = days_rank_mgr:list(0),
    Date = date:unixtime(),
    case lists:keyfind(RankId, 1, List) of
        {_, EndTime} when EndTime >= Date ->
            true;
        _ ->
            false
    end.

%% @doc 数据模块
data_mod() ->
    days_rank_data.
    %% case sys_env:get(open_timestamp) < 1541347200  of
    %%     true ->
    %%         days_rank_old_data;
    %%     _ ->
    %%         days_rank_data
    %% end.
