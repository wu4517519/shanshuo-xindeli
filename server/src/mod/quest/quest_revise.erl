%%----------------------------------------------------
%% 任务修正模块 角色登录 重新检验已接任务数据
%% 对部分正在进行中的未完成任务作特殊检验处理
%%（可能由于事件未能正常处理，或其它原因未产生事件，致使任务进度未能及时更新，重新登录时作更正处理）
%% @author shawn
%%----------------------------------------------------
-module(quest_revise).
-export([
        login_do_feat/1
         ,do/1
         , check_finish/1
         , camp_progs/5
         , do_list/3
         , check_quest_status/2]).

-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("pos.hrl").
-include("attr.hrl").
-include("package.hrl").
-include("item.hrl").
-include("day_goals.hrl").
-include("guild_quest.hrl").
-include("hallows.hrl").
-include("feat.hrl").
-include("holiday_lanterm.hrl").
-include("war_order.hrl").
-include("new_war_order.hrl").
-include("holiday_return.hrl").
-include("holiday_return_new.hrl").
-include("ios_mark.hrl").

-define(update_prog(Val),
    #quest_progress{target_val = TarVal, value = OldVal} = Prog,
    if
        Val >= TarVal -> Prog#quest_progress{finish = ?true, value = TarVal};
        Val > OldVal -> Prog#quest_progress{value = Val};
        true -> Prog
    end
).

%% @doc 检查完成状态
-spec check_finish(#role{}) -> #role{}.
check_finish(Role = #role{m_quest = MQuest = #m_quest{finished = Finished, quest = Quests}}) ->
    DoIds = [Id || #quest{id = Id} <- Quests],
    MaxPhase0 = find_max_phase(Finished, 0),
    MaxPhase  = find_max_phase(DoIds, MaxPhase0),
    L0 = quest_data:type_list(?quest_main),
    L1 = L0 -- DoIds,
    L2 = L1 -- Finished,
    NewFinished = check_need_auto_finish(L2, MaxPhase, Finished),
    NRole = Role#role{m_quest = MQuest#m_quest{finished = NewFinished}},
    {ok, NRole}.
find_max_phase([], MaxPhase) ->
    MaxPhase;
find_max_phase([Id | T], MaxPhase) ->
    case quest_data:get(Id) of
        #quest_data{phase = Phase, type = ?quest_main} -> find_max_phase(T, max(MaxPhase, Phase));
        _ -> find_max_phase(T, MaxPhase)
    end.
check_need_auto_finish([], _MaxPhase, Finished) ->
    Finished;
check_need_auto_finish([Id | T], MaxPhase, Finished) ->
    case quest_data:get(Id) of
        #quest_data{phase = Phase} when Phase < MaxPhase ->
            check_need_auto_finish(T, MaxPhase, [Id | Finished]);
        _ ->
            check_need_auto_finish(T, MaxPhase, Finished)
    end.

%%--------------------------------------------------------------------
%% @doc
%% 任务修正处理
%% <ol>
%% <li>检查并修正未过期的任务</li>
%% <li>检查任务和玩家事件的匹配情况，并进行修正</li>
%% </ol>
%% @end
%%--------------------------------------------------------------------
-spec login_do_feat(#role{}) -> {ok, #role{}}.
login_do_feat(Role) ->
    {ok, do_feat(Role)}.

-spec do(#role{}) -> #role{}.
do(Role) ->
    do_revise(Role).

do_feat(Role) ->
    do_revise_feat(Role).

do_revise(Role = #role{m_quest = Mquest = #m_quest{quest = Quests}}) ->
    Now = date:unixtime(),
    AcceptTimeQuest = revise_accept_time(Quests, []),
    Quests0 = [Q || Q = #quest{end_time = EndT} <- AcceptTimeQuest, (EndT =:= 0 orelse EndT > Now)], % 未过期的任务
    NewQuests = do_do(Role, quest, Quests0, []),
    Role#role{m_quest = Mquest#m_quest{quest = NewQuests}}.

do_revise_feat(Role = #role{m_feat = MFeat = #m_feat{doing = Quests}}) ->
    Now = date:unixtime(),
    AcceptTimeQuest = revise_accept_time(Quests, []),
    Quests0 = [Q || Q = #quest{end_time = EndT} <- AcceptTimeQuest, (EndT =:= 0 orelse EndT > Now)], % 未过期的任务
    NewQuests = do_do(Role, feat, Quests0, []),
    Role#role{m_feat = MFeat#m_feat{doing = NewQuests}}.

%% 修正任务列表
do_list(Role, Label, Quests) ->
    do_do(Role, Label, Quests, []).

%% @doc 任务状态处理
-spec check_quest_status(#role{}, #quest{}) -> #quest{}.
check_quest_status(Role, Quest = #quest{progress = Progs}) ->
    check_status(Role, Quest, Progs).

%%------------------------------------------
%% 内部方法
%%------------------------------------------

%% 更新所有任务
do_do(_Role, _Label, [], Quests) -> Quests;
do_do(Role, Label = quest, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case quest_data:get(Id) of
        #quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = feat, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case feat_data:get(Id) of
        #quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = room_feat, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case room_feat_data:get(Id) of
        #quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = room_grow, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case room_grow_data:get(Id) of
        #quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = days_rank, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case (days_rank:data_mod()):get_quest(Id) of
        #quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = guild_quest, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case guild_quest_data:get(Id) of
        #guild_quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #guild_quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = hallows_quest, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case hallows_data:get_quest(Id) of
        #hallows_quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #hallows_quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = hallows_look_quest, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case hallows_data:get_look_quest(Id) of
        #hallows_quest_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #hallows_quest_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = day_goals, [Quest = #grow_data{goal_id = Id, status = Finish, progress = Progs1} | T], Quests) ->
    case day_goals_data:get_grow_data(Id) of
        #grow_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewProgs2 = [check_progress_status(Prog, Quest, Role) || Prog <- NewProgs],
                    NewQuest = case lists:keyfind(?false, #quest_progress.finish, NewProgs2) of
                                   false -> Quest#grow_data{progress = NewProgs2, status = ?true}; %% 所有进度完成
                                   _ -> Quest#grow_data{progress = NewProgs2}
                               end,
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    %% 七日部分任务需要保存进度
                    do_do(Role, Label, T, Quests)
            end;
        #grow_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ ->
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_lanterm_adventure, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_lanterm_adventure_data:get(Id) of
        #holiday_lanterm_adventure_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_lanterm_adventure_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_lanterm_adventure1, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_lanterm_adventure_data:get(Id) of
        #holiday_lanterm_adventure_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_lanterm_adventure_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_lanterm_adventure2, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_lanterm_adventure_data:get(Id) of
        #holiday_lanterm_adventure_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_lanterm_adventure_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_lanterm_adventure3, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_lanterm_adventure_data:get(Id) of
        #holiday_lanterm_adventure_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_lanterm_adventure_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_return_feat, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_return_data:get_quest(Id) of
        #holiday_return_feat_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_return_feat_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_return_new_feat, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_return_new_data:get_quest(Id) of
        #holiday_return_new_feat_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #holiday_return_new_feat_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = day_goals_new, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case day_goals_new:get_quest(Id) of
        #grow_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #grow_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_war_order, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_war_order_data:get_quest(Id) of
        #war_order_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #war_order_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = holiday_new_war_order, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case holiday_new_war_order_data:get_quest(Id) of
        #new_war_order_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #new_war_order_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label = ios_mark, [Quest = #quest{id = Id, finish = Finish, progress = Progs1} | T], Quests) ->
    %% 只校验未完成的
    case ios_mark_data:get_quest(Id) of
        #ios_mark_data{progress = Progs2} when Finish =:= ?false ->
            case camp_progs(lists:keysort(#quest_progress.id, Progs1), Progs2, Quest, Role, []) of
                {ok, NewProgs} ->
                    NewQuest = check_status(Role, Quest, NewProgs),
                    do_do(Role, Label, T, [NewQuest | Quests]);
                false ->
                    %% 任务需求改了 放弃重做
                    do_do(Role, Label, T, Quests)
            end;
        #ios_mark_data{} ->
            do_do(Role, Label, T, [Quest | Quests]);
        _ -> %% 任务数据已清除
            do_do(Role, Label, T, Quests)
    end;
do_do(Role, Label, [I | T], Quests) ->
    do_do(Role, Label, T, [I | Quests]).

%% 进度比较处理
camp_progs([], [], _Quest, _Role, Progs) ->
    {ok, lists:reverse(Progs)};
camp_progs([P = #quest_progress{finish = ?true} | T1], [_ | T2], Quest, Role, Progs) -> % 该进度已完成
    camp_progs(T1, T2, Quest, Role, [P | Progs]);
camp_progs([P = #quest_progress{label = Label, target = Target, target_val = TarVal, param = Param} | T1], [#quest_progress{label = Label, target = Target, target_val = TarVal, param = Param} | T2], Quest, Role, Progs) -> % 进度数值与配置一致
    camp_progs(T1, T2, Quest, Role, [P | Progs]);
camp_progs([P = #quest_progress{label = Label} | T1], [#quest_progress{label = Label, target_val = TarVal, target = Target, param = Param} | T2], Quest, Role, Progs) ->
    NewP = check_progress_status(P#quest_progress{target_val = TarVal, target = Target, param = Param}, Quest, Role),
    camp_progs(T1, T2, Quest, Role, [NewP | Progs]);
camp_progs(_Progs, _NProgs, _Quest, _Role, _Acc) ->
    false.

%% 检验任务状态
check_status(Role = #role{}, Quest, Progs) ->
    NewProgs = [check_progress_status(Prog, Quest, Role) || Prog <- Progs],
    case lists:keyfind(?false, #quest_progress.finish, NewProgs) of
        false -> Quest#quest{progress = NewProgs, finish = ?true}; %% 所有进度完成
        _ -> Quest#quest{progress = NewProgs}
    end.

%% 修正任务接受时间
revise_accept_time([], Acc) -> Acc;
revise_accept_time([Quest = #quest{accept_time = undefined} | Rest], Acc) ->
    NewQuest = Quest#quest{accept_time = 0},
    revise_accept_time(Rest, [NewQuest | Acc]);
revise_accept_time([Quest | Rest], Acc) ->
    revise_accept_time(Rest, [Quest | Acc]).

%%---------------------------------
%% 校验任务进度
%%---------------------------------

%% 进度已完成 直接返回
check_progress_status(Prog = #quest_progress{finish = ?true}, _Quest, _Role) -> Prog;

%% 要求进入指定场景
check_progress_status(Prog = #quest_progress{label = evt_enter_map, target = Target, target_val = TargetVal}, _Quest, #role{pos = #pos{map_bid = Target}}) ->
    Prog#quest_progress{finish = ?true, value = TargetVal};

%% 物品使用
check_progress_status(Prog = #quest_progress{label = evt_use_item, target = Target}, _Quest, _Role = #role{p_eqm = #package{items = Items}}) ->
    case lists:keyfind(Target, #item.base_id, Items) of
        #item{} -> ?update_prog(1);
        _ -> Prog
    end;

%% 物品类型使用
check_progress_status(Prog = #quest_progress{label = evt_use_item_type, target = Target}, _Quest, _Role = #role{p_eqm = #package{items = Items}}) ->
    case lists:keyfind(Target, #item.type, Items) of
        #item{} -> ?update_prog(1);
        _ -> Prog
    end;

%% 要求获得多少物品
check_progress_status(Prog = #quest_progress{label = evt_get_item, target = Target}, _Quest, #role{p_bag = Bag}) when Target > 0 ->
    {_, Num} = package:count(by_base_id, Target, Bag),
    ?update_prog(Num);

%% 其它
check_progress_status(Prog, #grow_data{goal_id = QuestId}, Role) ->
    quest_prog_init:update(Prog, QuestId, Role);
check_progress_status(Prog, #quest{id = QuestId}, Role) ->
    quest_prog_init:update(Prog, QuestId, Role).
