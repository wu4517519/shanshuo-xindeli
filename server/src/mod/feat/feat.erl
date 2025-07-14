%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 成就
%%% @end
%%% Created :  6 May 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(feat).

%% APIs
-export([
         init/0
         , login/1
         , level_up/2
         , flush/2
         , open_next/2
         , zero_flush/2
         , reward/2
         , info/1
         , push_info/1
         , push_prog/2
         , accept_dungeon/2
        ]).

-include("common.hrl").
-include("role.hrl").
-include("trigger.hrl").
-include("gain.hrl").
-include("feat.hrl").
-include("quest.hrl").
-include("log.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-export([gm_accept/2, gm_del/2]).

%% @doc 接受一个成就
-spec gm_accept(#role{}, Id :: pos_integer()) -> {ok, #role{}} | {false, binary()}.
gm_accept(Role = #role{m_feat = #m_feat{doing = Quests}}, Id) ->
    case lists:keyfind(Id, #quest.id, Quests) of
        false ->
            NRole = do_calc_can_do(add, Role, feat_data:get(Id), push),
            {ok, NRole};
        _ ->
            {false, util:fbin("当前已接受成就Id:~w", [Id])}
    end.

%% @doc 删除一个成就
-spec gm_del(#role{}, Id :: pos_integer()) -> {ok, #role{}}.
gm_del(Role = #role{m_feat = MFeat = #m_feat{doing = Quests}}, Id) ->
    NewQuests = lists:keydelete(Id, #quest.id, Quests),
    NRole = Role#role{m_feat = MFeat#m_feat{doing = NewQuests}},
    {ok, NRole}.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 角色数据初始化
init() -> #m_feat{}.

%% @doc 角色登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Role1 = #role{m_feat = MFeat = #m_feat{doing = Quests}} = overdue(Role),
    Quests1 = quest_revise:do_list(Role1, feat, Quests),
    {NewQuests, NRole = #role{m_feat = #m_feat{finish = FinL}}} = quest:load_quest(Quests1, [], feat, Role1),
    NewRole = flush(NRole#role{m_feat = MFeat#m_feat{doing = NewQuests, finish = FinL}}, not_push),
    {ok, NewRole}.

%% @doc 刷新成就数据
-spec flush(#role{}, push | not_push) -> #role{}.
flush(Role, Push) ->
    NRole = calc_can_do(feat_data:list(), Role, Push),
    NRole.

%% @doc 角色升级
-spec level_up(#evt_levup{}, #role{}) -> #role{}.
level_up(#evt_levup{old_lev = OldLev, lev = Lev}, Role) ->
    do_level_up(OldLev, Lev, Role).
do_level_up(OldLev, Lev, Role) when Lev >= OldLev ->
    NRole = calc_can_do(feat_data:lev(OldLev), Role, push),
    do_level_up(OldLev + 1, Lev, NRole);
do_level_up(_OldLev, _Lev, Role) ->
    Role.

%% 开启下一个任务
-spec open_next(#role{}, PreId::non_neg_integer() | [non_neg_integer()]) -> #role{}.
open_next(Role, []) ->
    Role;
open_next(Role, [PreId | Rest]) ->
    NRole = open_next(Role, PreId),
    open_next(NRole, Rest);
open_next(Role, PreId) ->
    case feat_data:suffix_quest(PreId) of
        SufL = [_ | _] ->
            calc_can_do(SufL, Role, push);
        SufQ when is_integer(SufQ) andalso SufQ > 0 ->
            calc_can_do([SufQ], Role, push);
        _ ->
            Role
    end.

%% @doc 0点更新
-spec zero_flush(#role{}, #role{}) -> #role{}.
zero_flush(Role, _) ->
    NRole = overdue(Role),
    push_info(NRole),
    {ok, NRole}.

%% @doc 领取成就奖励
-spec reward(#role{}, [pos_integer()]) -> {ok, #role{}} | {false, bitstring()}.
reward(_Role, []) ->
    {false, ?T("没有想要领取的成就奖励")};
reward(Role, Ids) ->
    reward(Role, Ids, []).
reward(Role, [], DelIds) ->
    NRole = open_next(Role, DelIds),
    {ok, NRole};
reward(Role, [Id | T], DelIds) ->
    case do_reward(Role, Id) of
        {ok, NRole} -> reward(NRole, T, [Id | DelIds]);
        {false, Reason} when DelIds =:= [] -> {false, Reason};
        _ -> reward(Role, T, DelIds)
    end;
reward(Role, Unknow, _DelIds) ->
    ?ERR("[~ts]领取未知的成就奖励:~w", [Role#role.name, Unknow]),
    {false, ?T("无法领取未知的成就奖励")}.

%% @doc 成就面板信息
-spec info(#role{}) -> list().
info(#role{m_feat = #m_feat{doing = DoL, overdue = OverL}}) ->
    DoL ++ [#quest{id = Id1, finish = ?quest_status_overdue} || Id1 <- OverL].

%% @doc 推送成就任务数据
-spec push_info(#role{}) -> ok.
push_info(Role) ->
    Info = info(Role),
    role:pack_send(Role, 16400, {Info}),
    ok.

%% @doc 更新成就进度
-spec push_prog(#role{}, [#quest{}]) -> ok.
push_prog(Role, Quests) ->
    role:pack_send(Role, 16401, {Quests}),
    ok.

%% @doc 通关剧情副本接受成就
-spec accept_dungeon(#role{}, DunId :: integer()) -> #role{}.
accept_dungeon(Role, DunId) ->
    case feat_data:dungeon_feat(DunId) of
        Ids = [_ | _] ->
            calc_can_do(Ids, Role, push);
        _ -> Role
    end.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% 过期处理
overdue(Role = #role{m_feat = MFeat = #m_feat{doing = Quests, overdue = OverL}}) ->
    Now = date:unixtime() - 1,
    NewQuests = [Quest || Quest = #quest{end_time = EndT, finish = Finish} <- Quests, (Finish =:= ?true orelse EndT > Now orelse EndT =:= 0)],
    NewOverL = [Id || #quest{id = Id, end_time = EndT, finish = ?false} <- Quests, EndT =< Now, EndT > 0],
    Role#role{m_feat = MFeat#m_feat{doing = NewQuests, overdue = OverL ++ NewOverL}}.

%% 计算哪些成就可接受
calc_can_do([], Role, _Push) ->
    Role;
calc_can_do([Id | T], Role, Push) ->
    NRole = case feat_data:get(Id) of
                Data = #quest_data{} ->
                    do_calc_can_do([lev, finish, doing, pre_quest, condition, add], Role, Data, Push);
                _ ->
                    ?ERR("[~ts]没有成就数据:~w", [Role#role.name, Id]),
                    Role
            end,
    calc_can_do(T, NRole, Push).

do_calc_can_do([], Role, _Data, _Push) ->
    Role;
do_calc_can_do([Label | T], Role, Data, Push) ->
    case do_calc_can_do(Label, Role, Data, Push) of
        true -> do_calc_can_do(T, Role, Data, Push);
        {ok, NRole} -> do_calc_can_do(T, NRole, Data, Push);
        _ -> Role
    end;
do_calc_can_do(finish, #role{m_feat = #m_feat{finish = FinL, overdue = OverL}}, #quest_data{id = Id}, _Push) ->
    lists:keyfind(Id, 1, FinL) =:= false andalso lists:member(Id, OverL) =:= false;
do_calc_can_do(doing, #role{m_feat = #m_feat{doing = DoL}}, #quest_data{id = Id}, _Push) ->
    lists:keyfind(Id, #quest.id, DoL) =:= false;
do_calc_can_do(lev, #role{lev = Lev}, #quest_data{lev = MinLev}, _Push) ->
    Lev >= MinLev;
do_calc_can_do(pre_quest, #role{m_feat = #m_feat{finish = FinL}}, #quest_data{pre_quest = PreId}, _Push) ->
    case PreId of
        [0 | PreList] ->
            pre_quest_check(all, PreList, FinL);
        PreList = [_ | _] ->
            pre_quest_check(one, PreList, FinL);
        PreId when is_integer(PreId) andalso PreId > 0 ->
            pre_quest_check(one, [PreId], FinL);
        _ -> true
    end;
do_calc_can_do(condition, Role, #quest_data{condition = Conds}, _Push) ->
    role_cond:check(Conds, Role) =:= true;
do_calc_can_do(
    add,
    Role = #role{m_feat = MFeat = #m_feat{doing = DoL}},
    #quest_data{id = Id, pre_quest = PreQ, progress = Progress, val_from_prev = ValFromPrev, end_time = EndT},
    Push
   ) ->
    Progress0 = get_val_from_prev(ValFromPrev, Progress, PreQ),
    Progress1 = quest_prog_init:do(Role, Progress0, Id),
    Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
        [] -> ?true;
        _ -> ?false
    end,
    {NewProgress, Role1} = quest:load_progress(Progress1, feat, Id, [], Role),
    NewEndT = case EndT > 0 of
                   true -> date:unixtime(zero) + EndT;
                   _ -> 0
               end,
    NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress, end_time = NewEndT},
    NRole = Role1#role{m_feat = MFeat#m_feat{doing = [NewQuest | DoL]}},
    case Push of
        push -> push_prog(NRole, [NewQuest]);
        _ -> skip
    end,
    {ok, NRole}.

%% 获取继承前置任务的目标值
get_val_from_prev(?true, Progs, PreQ) when is_integer(PreQ) andalso PreQ > 0 ->
    case feat_data:get(PreQ) of
        #quest_data{progress = PreProgs} when length(Progs) =:= length(PreProgs) ->
            do_get_val_from_prev(Progs, PreProgs, []);
        _ ->
            Progs
    end;
get_val_from_prev(Bool = ?true, Progs, [PreQ]) ->
    get_val_from_prev(Bool, Progs, PreQ);
get_val_from_prev(_ValFromPrev, Progs, _) ->
    Progs.
do_get_val_from_prev([], [], Progs) ->
    lists:reverse(Progs);
do_get_val_from_prev([Prog | T1], [#quest_progress{target_val = TarVal} | T2], Progs) ->
    do_get_val_from_prev(T1, T2, [Prog#quest_progress{value = TarVal} | Progs]).

%% 奖励处理
do_reward(Role = #role{m_feat = #m_feat{doing = DoL, finish = FinL}}, Id) ->
    case lists:keyfind(Id, #quest.id, DoL) of
        #quest{finish = ?true} ->
            case feat_data:get(Id) of
                #quest_data{commit_rewards = RewardsCfg} ->
                    Rewards = format:val_to_gain(RewardsCfg, make_feat),
                    case role_gain:do_notice(Role, Rewards, #gain_loss_opts{type = ?gain_notice_text}) of
                        {ok, GainRole = #role{m_feat = MFeat = #m_feat{doing = DoL1, finish = FinL1}}} ->
                            NewDoL = lists:keydelete(Id, #quest.id, DoL1),
                            FTime = date:unixtime(),
                            NewMFeat = MFeat#m_feat{doing = NewDoL, finish = [{Id, FTime} | FinL1]},
                            NewRole = GainRole#role{m_feat = NewMFeat},
                            log:log_gain(Rewards, Role, NewRole, ?log_feat, util:fbin("领取成就奖励:~w", [Id])),
                            %% push_prog(NewRole, [Q#quest{finish = ?quest_status_reward}]),
                            {ok, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        _ ->
                            {false, ?T("无法领取成就奖励")}
                    end;
                _ ->
                    {false, ?T("成就基础数据不存在")}
            end;
        #quest{finish = ?false} ->
            {false, ?T("该成就未完成，无法领取奖励")};
        false ->
            case lists:keyfind(Id, 1, FinL) of
                false ->
                    {false, ?T("成就不存在")};
                _ ->
                    {false, ?T("奖励已领取")}
            end;
        _ ->
            {false, ?T("成就不存在")}
    end.

%% 是否至少其中一个任务是完成的
pre_quest_check(all, [], _Finished) -> true;
pre_quest_check(one, [], _Finished) -> false;
pre_quest_check(one = Label, [H | T], Finished) ->
    case lists:keyfind(H, 1, Finished) of
        {H, _} -> true;    %% 完成任意一个
        _ -> pre_quest_check(Label, T, Finished)
    end;
pre_quest_check(all = Label, [H | T], Finished) ->
    case lists:keyfind(H, 1, Finished) of
        false -> false;  %% 要求所有完成 有一个未完成
        _ -> pre_quest_check(Label, T, Finished)
    end.
