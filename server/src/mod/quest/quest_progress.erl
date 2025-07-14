%%----------------------------------------------------
%% 任务进度处理
%% @author shawn
%% @end
%%----------------------------------------------------
-module(quest_progress).
-export([
         event/7
         , monitor_event/8
         , remove_monitor/4
         , monitor_quest_prog/4
    ]
).
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("trigger.hrl").
-include("pos.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("unit.hrl").
-include("partner.hrl").
-include("feat.hrl").
-include("combat.hrl").
-include("var.hrl").
-include("star.hrl").
-include("market_silver.hrl").
-include("formation.hrl").
-include("days_rank.hrl").
-include("day_goals.hrl").
-include("guild_quest.hrl").
-include("dial.hrl").
-include("hallows.hrl").
-include("package.hrl").
-include("holiday_lanterm.hrl").
-include("holiday.hrl").
-include("holiday_boss.hrl").
-include("war_order.hrl").
-include("combat.hrl").
-include("role_room.hrl").
-include("holiday_return.hrl").
-include("home_pet.hrl").
-include("sprite.hrl").
-include("holiday_return_new.hrl").
-include("new_war_order.hrl").

-define(add_prog(Num), %% 进度值增加
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = Finish}} when Finish =/= ?false -> remove;
        {ok, Quest, P = #quest_progress{target_val = TargetVal, value = Value, param = Param}}
        when Value + Num >= TargetVal ->
            %% 增加后变为完成
            RemoveRole = drama_quest:remove_task_unit(Role, Param),
            Role1 = monitor_quest_prog(Label, P, Quest, RemoveRole),
            NewP = P#quest_progress{finish = ?true, value = TargetVal, trigger = undefined},
            {remove, update(Role1, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{value = Value}} ->
            %% 只增加进度
            NewP = P#quest_progress{finish = ?false, value = Value + Num},
            {ok, update(Role, Label, Quest, ProgressId, NewP)}
    end).
-define(add_room_prog(Num), %% 成长之路进度值增加
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = Finish}} when Finish =/= ?false -> remove;
        {ok, Quest, P = #quest_progress{target_val = TargetVal, value = Value, param = Param}}
        when Value + Num >= TargetVal ->
            %% 增加后变为完成
            RemoveRole = drama_quest:remove_task_unit(Role, Param),
            Role1 = monitor_quest_prog(Label, P, Quest, RemoveRole),
            NewP = P#quest_progress{finish = ?true, value = TargetVal, trigger = undefined, ext_data = [{cache, Cache}]},
            {remove, update(Role1, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{value = Value}} ->
            %% 只增加进度
            NewP = P#quest_progress{finish = ?false, value = Value + Num, ext_data = [{cache, Cache}]},
            {ok, update(Role, Label, Quest, ProgressId, NewP)}
    end).
-define(set_mon_prog(NewVal), %% 设置监控进度值
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = ?false}} ->
            NewRole = role_trigger:del(TriRef, Role),
            {remove, NewRole};
        {ok, Quest, P = #quest_progress{target_val = TargetVal}}
        when NewVal < TargetVal ->
            %% 少于目标值
            FalseP = P#quest_progress{finish = ?false, value = NewVal},
            RemoveRole = role_trigger:del(TriRef, Role),
            {[NewP], NewRole} = quest:load_progress([FalseP], Label, QuestId, [], RemoveRole),
            {remove, update(NewRole, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{value = Value}} when NewVal >= Value ->
            %% 使用新值
            NewP = P#quest_progress{value = NewVal},
            {ok, update(Role, Label, Quest, ProgressId, NewP)};
        _ ->
            ok
    end).
-define(set_room_prog(NewVal), %% 进度值设置
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = Finish}} when Finish =/= ?false -> remove;
        {ok, Quest, P = #quest_progress{target_val = TargetVal, param = Param}}
        when NewVal >= TargetVal ->
            %% 改为新值后进度完成
            RemoveRole = drama_quest:remove_task_unit(Role, Param),
            Role1 = monitor_quest_prog(Label, P, Quest, RemoveRole),
            NewP = P#quest_progress{finish = ?true, value = TargetVal, trigger = undefined, ext_data = [{cache, Cache}]},
            {remove, update(Role1, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{value = OldVal}} when NewVal > OldVal ->
            %% 新值比当前值大 用新值
            NewP = P#quest_progress{finish = ?false, value = NewVal, ext_data = [{cache, Cache}]},
            {ok, update(Role, Label, Quest, ProgressId, NewP)};
        _ ->
            %% 新值比原值小 不处理
            ok
    end).
-define(set_prog(NewVal), %% 进度值设置
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = Finish}} when Finish =/= ?false -> remove;
        {ok, Quest, P = #quest_progress{target_val = TargetVal, param = Param}}
        when NewVal >= TargetVal ->
            %% 改为新值后进度完成
            RemoveRole = drama_quest:remove_task_unit(Role, Param),
            Role1 = monitor_quest_prog(Label, P, Quest, RemoveRole),
            NewP = P#quest_progress{finish = ?true, value = TargetVal, trigger = undefined},
            {remove, update(Role1, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{value = OldVal}} when NewVal > OldVal ->
            %% 新值比当前值大 用新值
            NewP = P#quest_progress{finish = ?false, value = NewVal},
            {ok, update(Role, Label, Quest, ProgressId, NewP)};
        _ ->
            %% 新值比原值小 不处理
            ok
    end).
-define(set_prog2(NewVal), %% 进度值设置
    case fetch(Role, Label, QuestId, ProgressId) of
        {error, role} -> {ok, Role};
        {error, _} -> remove;
        {ok, _Quest, #quest_progress{finish = Finish}} when Finish =/= ?false -> remove;
        {ok, Quest, P = #quest_progress{target_val = TargetVal, param = Param}}
            when NewVal >= TargetVal ->
            %% 改为新值后进度完成
            RemoveRole = drama_quest:remove_task_unit(Role, Param),
            Role1 = monitor_quest_prog(Label, P, Quest, RemoveRole),
            NewP = P#quest_progress{finish = ?true, value = TargetVal, trigger = undefined},
            {remove, update(Role1, Label, Quest, ProgressId, NewP)};
        {ok, Quest, P = #quest_progress{}}  ->
            %% 新值更换当前值
            NewP = P#quest_progress{finish = ?false, value = NewVal},
            {ok, update(Role, Label, Quest, ProgressId, NewP)};
        _ ->
            ok
    end).
%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 查找指定的进度
-spec fetch(#role{}, Label::quest, QuestId::pos_integer(), ProgressId::pos_integer()) ->
    {ok, #quest{}, #quest_progress{}} | {error, Reason::term()}.
fetch(#role{name = _Name, m_quest = #m_quest{quest = Quests}}, quest, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        false ->
            ?DEBUG("角色[~ts]未接受编号为[~w]的任务", [_Name, QuestId]),
            {error, quest_not_found};
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("任务[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end
    end;
fetch(#role{name = Name, m_feat = #m_feat{doing = Quests}}, feat, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("成就[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的成就", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_room_feat = #m_room_feat{doing = Quests}}, room_feat, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("个人空间成就[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的个人空间成就", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_room_grow = #m_room_grow{doing = Quests}}, room_grow, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
%%                    ?ERR("个人成长之路[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
%%            ?ERR("角色[~ts]未接受编号为[~w]的个人成长之路任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_days_ranks = #m_days_rank{doing = Quests}}, days_rank, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("成就[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的成就", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_day_goals = #m_day_goals{grow_list = GrowList}}, day_goals, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #grow_data.goal_id, GrowList) of
        Q = #grow_data{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("七日目标[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的七日目标", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_guild_quest = #m_guild_quest{list = List}}, guild_quest, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("guild_quest[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的七日目标", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_hallows = #m_hallows{quest_list = List}}, hallows_quest, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("hallows_quest[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的神器任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_hallows = #m_hallows{look_quest_list = List}}, hallows_look_quest, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("hallows_look_quest[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的圣器幻化进度", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_lanterm_adventure = #m_lanterm_adventure{quest_list = List}}, holiday_lanterm_adventure, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_lanterm_adventure[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_lanterm_adventure1 = #m_lanterm_adventure1{quest_list = List}}, holiday_lanterm_adventure1, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_lanterm_adventure1[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_lanterm_adventure2 = #m_lanterm_adventure2{quest_list = List}}, holiday_lanterm_adventure2, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_lanterm_adventure2[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_lanterm_adventure3 = #m_lanterm_adventure3{quest_list = List}}, holiday_lanterm_adventure3, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_lanterm_adventure3[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_holiday_return_feat = #m_holiday_return_feat{quest_list = List}}, holiday_return_feat, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_lanterm_adventure[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_holiday_return_new = #m_holiday_return_new{quest_list = List}}, holiday_return_new_feat, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, List) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_holiday_return_new[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的元宵冒险任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_day_goals = #m_day_goals{new_grow_list = GrowList}}, day_goals_new, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, GrowList) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("新七日目标[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的新七日目标", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_war_order = #m_war_order{quest_list = QuestList}}, holiday_war_order, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, QuestList) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_war_order[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的战令任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(#role{name = Name, m_new_war_order = #m_new_war_order{quest_list = QuestList}}, holiday_new_war_order, QuestId, ProgressId) ->
    case lists:keyfind(QuestId, #quest.id, QuestList) of
        Q = #quest{progress = Progress} ->
            case lists:keyfind(ProgressId, #quest_progress.id, Progress) of
                false ->
                    ?ERR("m_new_war_order[~w]中不存在编号为[~w]的进度", [QuestId, ProgressId]),
                    {error, progress_not_found};
                P -> {ok, Q, P}
            end;
        false ->
            ?ERR("角色[~ts]未接受编号为[~w]的战令任务", [Name, QuestId]),
            {error, quest_not_found}
    end;
fetch(Role, _Label, QuestId, ProgressId) ->
    fetch(Role, quest, QuestId, ProgressId).

%% @doc 更新指定的进度
-spec update(#role{}, Label::quest, QuestId::pos_integer(), ProgressId::pos_integer(), #quest_progress{}) -> #role{}.
update(Role = #role{m_quest = Mquest = #m_quest{quest = Quests}}, quest, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] ->
            %% 所有进度完成 本任务可提交
            NewQ = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQ),
            case quest_data:get(QuestId) of
                #quest_data{commit_type = ?quest_commit_type_auto} ->
                    role:redirect(Role, 10406, {QuestId}),
                    ok;
                _ ->
                    role:pack_send(Role, 10409, {[NewQ]}),
                    ok
            end,
            role_trigger:fire(#evt_finish_quest{id = QuestId}, Role#role{m_quest = Mquest#m_quest{quest = NewQuests}});
        _ ->
            %% 有进度没完成 还不能提交
            NewQ = Q#quest{finish = ?false, progress = NewP},
            role:pack_send(Role, 10409, {[NewQ]}),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQ),
            Role#role{m_quest = Mquest#m_quest{quest = NewQuests}}
    end;
update(Role = #role{m_feat = MFeat = #m_feat{doing = Quests}}, feat, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            %% role:pack_send(Role, 16408, {QuestId}),
            case feat_data:get(QuestId) of
                #quest_data{commit_type = ?quest_commit_type_auto} ->
                    role:redirect(Role, 16402, {QuestId}),
                    ok;
                _ ->
                    feat:push_prog(Role, [NewQuest]),
                    ok
            end,
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            NRole = Role#role{m_feat = MFeat#m_feat{doing = NewQuests}},
            feat:open_next(NRole, QuestId);
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            feat:push_prog(Role, [NewQuest]),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            Role#role{m_feat = MFeat#m_feat{doing = NewQuests}}
    end;
update(Role = #role{m_room_feat = MFeat = #m_room_feat{doing = Quests}}, room_feat, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            %% role:pack_send(Role, 16408, {QuestId}),
            case room_feat_data:get(QuestId) of
                #quest_data{commit_type = ?quest_commit_type_auto} ->
                    role:redirect(Role, 25812, {QuestId}),
                    ok;
                _ ->
                    room_feat:push_prog(Role, [NewQuest]),
                    ok
            end,
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            NRole = Role#role{m_room_feat = MFeat#m_room_feat{doing = NewQuests}},
            room_feat:open_next(NRole, QuestId);
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            room_feat:push_prog(Role, [NewQuest]),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            Role#role{m_room_feat = MFeat#m_room_feat{doing = NewQuests}}
    end;
update(Role = #role{m_days_ranks = MFeat = #m_days_rank{doing = Quests}}, days_rank, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            case (days_rank:data_mod()):get_quest(QuestId) of
                #quest_data{commit_type = ?quest_commit_type_auto} ->
                    role:redirect(Role, 16402, {QuestId}),
                    ok;
                _ ->
                    days_rank:push_prog(Role, [NewQuest]),
                    ok
            end,
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            Role#role{m_days_ranks = MFeat#m_days_rank{doing = NewQuests}};
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            days_rank:push_prog(Role, [NewQuest]),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            Role#role{m_days_ranks = MFeat#m_days_rank{doing = NewQuests}}
    end;
update(Role = #role{m_day_goals = MGoals = #m_day_goals{grow_list = GrowList}}, day_goals, Q = #grow_data{goal_id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    [#quest_progress{value = Val}] = NewP,
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#grow_data{progress = NewP, condition = Val, status = ?true},
            NewGrowList = lists:keyreplace(QuestId, #grow_data.goal_id, GrowList, NewQuest),
            NewRole = Role#role{m_day_goals = MGoals#m_day_goals{grow_list = NewGrowList}},
            day_goals:push_quest(NewRole),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#grow_data{progress = NewP, condition = Val},
            NewGrowList = lists:keyreplace(QuestId, #grow_data.goal_id, GrowList, NewQuest),
            Role#role{m_day_goals = MGoals#m_day_goals{grow_list = NewGrowList}}
    end;
update(Role, guild_quest, Q, _ProgressId, P) ->
    guild_quest:update(Role, Q, P);
update(Role, hallows_quest, Q, _ProgressId, P) ->
    hallows:update_quest(Role, Q, P);
update(Role, hallows_look_quest, Q, _ProgressId, P) ->
    hallows_look:update_quest(Role, Q, P);
update(Role = #role{m_lanterm_adventure = MLanterm = #m_lanterm_adventure{quest_list = Quests}}, holiday_lanterm_adventure, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure:push_quest_info(NewQuest),
            NewRole = Role#role{m_lanterm_adventure = MLanterm#m_lanterm_adventure{quest_list = NewQuests}},
            holiday:push_bid_can_reward(NewRole, ?hd_93018_func_lantern_adventure),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure:push_quest_info(NewQuest),
            Role#role{m_lanterm_adventure = MLanterm#m_lanterm_adventure{quest_list = NewQuests}}
    end;
update(Role = #role{m_lanterm_adventure1 = MLanterm = #m_lanterm_adventure1{quest_list = Quests}}, holiday_lanterm_adventure1, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure1:push_quest_info(NewQuest),
            NewRole = Role#role{m_lanterm_adventure1 = MLanterm#m_lanterm_adventure1{quest_list = NewQuests}},
            holiday:push_bid_can_reward(NewRole, ?hd_93031_func_lantern_adventure),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure1:push_quest_info(NewQuest),
            Role#role{m_lanterm_adventure1 = MLanterm#m_lanterm_adventure1{quest_list = NewQuests}}
    end;
update(Role = #role{m_lanterm_adventure2 = MLanterm = #m_lanterm_adventure2{quest_list = Quests}}, holiday_lanterm_adventure2, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure2:push_quest_info(NewQuest),
            NewRole = Role#role{m_lanterm_adventure2 = MLanterm#m_lanterm_adventure2{quest_list = NewQuests}},
            holiday:push_bid_can_reward(NewRole, ?hd_93032_func_lantern_adventure),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure2:push_quest_info(NewQuest),
            Role#role{m_lanterm_adventure2 = MLanterm#m_lanterm_adventure2{quest_list = NewQuests}}
    end;
update(Role = #role{m_lanterm_adventure3 = MLanterm = #m_lanterm_adventure3{quest_list = Quests}}, holiday_lanterm_adventure3, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure3:push_quest_info(NewQuest),
            NewRole = Role#role{m_lanterm_adventure3 = MLanterm#m_lanterm_adventure3{quest_list = NewQuests}},
            holiday:push_bid_can_reward(NewRole, ?hd_93033_func_lantern_adventure),
            holiday:push_bid_can_reward(NewRole, ?hd_9993033_func_lantern_adventure),
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_lanterm_adventure3:push_quest_info(NewQuest),
            Role#role{m_lanterm_adventure3 = MLanterm#m_lanterm_adventure3{quest_list = NewQuests}}
    end;
update(Role = #role{m_holiday_return_feat = MLanterm = #m_holiday_return_feat{quest_list = Quests}}, holiday_return_feat, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_return_feat:push_quest_info(NewQuest),
            NewRole = Role#role{m_holiday_return_feat = MLanterm#m_holiday_return_feat{quest_list = NewQuests}},
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_return_feat:push_quest_info(NewQuest),
            Role#role{m_holiday_return_feat = MLanterm#m_holiday_return_feat{quest_list = NewQuests}}
    end;
update(Role = #role{m_holiday_return_new = MLanterm = #m_holiday_return_new{quest_list = Quests}}, holiday_return_new_feat, Q = #quest{id = QuestId, progress = Progress}, ProgressId, P) ->
    NewP = lists:keyreplace(ProgressId, #quest_progress.id, Progress, P),
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?true},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_return_new_feat:push_quest_info(NewQuest),
            NewRole = Role#role{m_holiday_return_new = MLanterm#m_holiday_return_new{quest_list = NewQuests}},
            NewRole;
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            holiday_return_new_feat:push_quest_info(NewQuest),
            Role#role{m_holiday_return_new = MLanterm#m_holiday_return_new{quest_list = NewQuests}}
    end;
update(Role, day_goals_new, Q, _ProgressId, P) ->
    day_goals_new:update_quest(Role, Q, P);
update(Role, holiday_war_order, Q, _ProgressId, P) ->
    holiday_war_order:update_quest(Role, Q, P);
update(Role, holiday_new_war_order, Q, _ProgressId, P) ->
    holiday_new_war_order:update_quest(Role, Q, P);
update(Role, room_grow, Q, _ProgressId, P) ->
    room_grow:update(Role, Q, P);
update(Role, ios_mark, Q, _ProgressId, P) ->
    ios_mark:update_quest(Role, Q, P);
update(Role = #role{name = Name}, _Label, _Quest, _ProgressId, _P) ->
    ?ERR("角色[~ts]更新任务进度出错:_Label:~w Quest:~w ProgressId:~w", [Name, _Label, _Quest, _ProgressId]),
    Role.

%% ----------------------------------------------------
%% @doc 进度事件处理
%% * 事件数据结构由trigger.hrl中定义，且相应的模块必须在正确的时间回调
%% * 任务配置表中的写入的事件需要这里实现处理方式才有效
%% * 此机制可以实现绝大部分的任务需求
%% ----------------------------------------------------
-spec event(Evt::tuple(), #role{}, Label::quest, QuestId::pos_integer(), ProgressId::pos_integer(), Target::non_neg_integer(), Param::list()) ->
    ok | remove | {remove, #role{}} | {ok, #role{}}.

%% 升级事件
event(#evt_levup{}, Role = #role{lev = Lev}, Label, QuestId, ProgressId, _Target, []) ->
    ?set_prog(Lev);

%% 升级事件
event(#evt_levup{}, Role = #role{lev = Lev}, Label, QuestId, ProgressId, _Target, [{open_day, Day}]) ->
    case game_lib:server_open_time(day) =:= Day of
        true ->
            ?set_prog(Lev);
        _ ->
            ok
    end;

%% 活跃任务事件
event(#evt_guild_quest_lev{lev = Lev}, Role = #role{}, Label, QuestId, ProgressId, _Target, []) ->
    ?set_prog(Lev);

%% 登录
event(#evt_cli_loaded{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
event(#evt_cli_loaded{}, Role = #role{m_var = #m_var{acc_days = AccDays}}, Label, QuestId, ProgressId, _Target, [acc]) -> % 累计登录
    ?set_prog(AccDays);
event(#evt_cli_loaded{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 杀怪事件 胜利
event(#evt_kill_npc{host_base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, Target, [])
    when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(Num);
event(#evt_kill_npc{host_base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, Target, _Param)
    when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(Num);
event(#evt_kill_npc{host_base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{unit_minor_type, Type}]) ->
    case unit_data:get(BaseId) of
        #unit_data{minor_type = Type} -> ?add_prog(Num);
        _ -> ok
    end;
event(#evt_kill_npc{host_base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, Param = [_ | _]) ->
    case lists:member(BaseId, Param) of
        true -> ?add_prog(Num);
        _ -> ok
    end;
%% 忽略不符合要求的杀怪事件
event(_Evt = #evt_kill_npc{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 杀怪事件 失败
event(#evt_kill_npc_lose{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, Target, _Param) when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(Num);
%% 忽略不符合要求的杀怪事件
event(#evt_kill_npc_lose{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 与单位战斗
event(#evt_fight_unit{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, Target, _Param) when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(Num);
%% 忽略不符合要求的杀怪事件
event(#evt_fight_unit{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 发起战斗
event(#evt_combat_start{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
event(#evt_combat_start{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 操作指定类型地图单位
event(#evt_unit_click{base_id = BaseId}, Role, Label, QuestId, ProgressId, Target, [])
    when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(1);
event(#evt_unit_click{base_id = BaseId}, Role, Label, QuestId, ProgressId, Target, _Param)
    when BaseId =:= Target orelse Target =:= 0 ->
    ?add_prog(1);
event(#evt_unit_click{base_id = BaseId}, Role, Label, QuestId, ProgressId, _Target, Param = [_ | _]) ->
    case lists:member(BaseId, Param) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_unit_click{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 获得物品事件
event(#evt_get_item{base_id = Target, num = Num}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(Num);
%% 获得X个Y品质的命格（商店也可获得）
event(#evt_get_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{star_divination_quality, Quality}]) ->
    case item_data:get(BaseId) of
        #item_base{quality = Quality, type = Type} ->
            case lists:member(Type, ?all_star_natal_type) of
                true -> ?add_prog(Num);
                _ -> ok
            end;
        _ -> ok
    end;
%% 获得X个Y品质的装备（商店也可获得）
event(#evt_get_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{eqm_quality, Quality}]) ->
    case item_data:get(BaseId) of
        #item_base{quality = Quality, type = Type} ->
            case lists:member(Type, ?all_partner_eqm_type) of
                true -> ?add_prog(Num);
                _ -> ok
            end;
        _ -> ok
    end;
%% 获得X个Y品质的精灵（商店也可获得）
event(#evt_get_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{sprite_quality, Quality}]) ->
    case item_data:get(BaseId) of
        #item_base{quality = QualityT, type = ?item_type_sprite} when QualityT >= Quality ->
            ?add_prog(Num);
        _ -> ok
    end;
%% 获得X个Y品质的精灵（商店也可获得）
event(#evt_get_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{sprite_egg_quality, Quality}]) ->
    case item_data:get(BaseId) of
        #item_base{quality = QualityT, type = ?item_type_sprite_egg} when QualityT >= Quality ->
            ?add_prog(Num);
        _ -> ok
    end;
%% 获取萌兽出行的物品
event(#evt_get_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, [{home_pet_item, ItemType}]) ->
    case item_data:get(BaseId) of
        #item_base{type = Type} ->
            case lists:member(Type, ?all_home_pet_out_type) of
                true ->
                    if
                        ItemType == 0 -> ?add_prog(Num);
                        ItemType == Type -> ?add_prog(Num);
                        true ->
                            ok
                    end;
                _ -> ok
            end;
        _ -> ok
    end;
%% 忽略不符合要求的获得物品事件
event(#evt_get_item{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 使用物品事件
event(#evt_use_item{base_id = Target, num = Num}, Role, Label, QuestId, ProgressId, Target, []) ->
    ?add_prog(Num);
%% 忽略不符合要求的使用物品事件
event(#evt_use_item{base_id = BaseId, num = Num}, Role, Label, QuestId, ProgressId, _Target, Param) ->
    case is_list(Param) andalso lists:member(BaseId, Param) of
        true ->
            ?add_prog(Num);
        _ ->
            ok
    end;

%% 使用物品类型事件
event(#evt_use_item_type{type = Type}, Role, Label, QuestId, ProgressId, Type, []) ->
    ?add_prog(1);
%% 忽略不符合要求的使用物品事件
event(#evt_use_item_type{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 删除物品事件
event(#evt_del_item{base_id = Target, num = Num}, Role, Label, QuestId, ProgressId, Target, []) ->
    ?add_prog(Num);
%% 忽略不符合要求的删除物品事件
event(#evt_del_item{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 获得蓝钻
event(#evt_gain_gold{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去蓝钻
event(#evt_loss_gold{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 获得红钻
event(#evt_gain_red_gold{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去红钻
event(#evt_loss_red_gold{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去红蓝钻
event(#evt_loss_red_gold_or_gold{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 获得金币事件
event(#evt_gain_coin{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去金币事件
event(#evt_loss_coin{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去金币事件
event(#evt_loss_hero_exp{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 获得银币事件
event(#evt_gain_silver_coin{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 失去银币事件
event(#evt_loss_silver_coin{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);


%% 获得体力事件
event(#evt_gain_energy{val = Num}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Num);

%% 扣除体力事件
event(#evt_loss_energy{val = Num}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Num);

%% 扣除神格
event(#evt_loss_hero_soul{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 活动活跃度
event(#evt_gain_activity{val = Num}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Num);

%% 获得帮会贡献
event(#evt_gain_guild{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 消耗帮会贡献
event(#evt_loss_guild{val = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 充值
event(#evt_pay{gold = Target}, Role, Label, QuestId, ProgressId, 0, []) -> % 充值任意金额
    ?add_prog(Target);
event(#evt_pay{gold = Target}, Role, Label, QuestId, ProgressId, Target, []) -> % 充值指定金额
    ?add_prog(1);
event(#evt_pay{info = Opt}, Role, Label, QuestId, ProgressId, _Target, [rmb]) -> % 充值金额
    VipExp = maps:get(vip_exp, Opt, 0),
    Rmb = util:round(VipExp / 10),
    ?add_prog(Rmb);
event(#evt_pay{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 充值
event(#evt_charge_acc{gold = Gold}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 充值任意金额
    ?add_prog(Gold);

%% 接受任务事件
event(#evt_accept_quest{id = QuestId}, Role, Label, QuestId, ProgressId, QuestId, _Param) ->
    ?add_prog(1);
event(#evt_accept_quest{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 提交任务事件
event(#evt_commit_quest{id = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_commit_quest{id = Id}, Role, Label, QuestId, ProgressId, _Target, [{type, Type}]) ->
    case quest_data:get(Id) of
        #quest_data{type = Type} -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_commit_quest{id = Id}, Role, Label, QuestId, ProgressId, _Target, [quest_daily]) ->
    case quest_data:get(Id) of
        #quest_data{type = ?quest_daily} -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_commit_quest{id = Id}, Role, Label, QuestId, ProgressId, _Target, [{group, GroupId, Layer}]) ->
    case quest_data:get(Id) of
        #quest_data{group = GroupId, layer = Layer} ->
            ?add_prog(1);
        _ -> ok
    end;
event(#evt_commit_quest{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 播放剧情
event(#evt_broadcast_drama{base_id = DramaBid}, Role, Label, QuestId, ProgressId, Target, _Param)
    when DramaBid =:= Target ->
    ?set_prog(1);
event(#evt_broadcast_drama{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 总战力达到X
event(#evt_power{}, Role = #role{power = Power}, Label, QuestId, ProgressId, LimitPower, [no_show]) when Power >= LimitPower ->
    ?add_prog(1);
event(#evt_power{}, _Role, _Label, _QuestId, _ProgressId, _LimitPower, [no_show]) ->
    ok;
event(#evt_power{}, Role = #role{power = Power}, Label, QuestId, ProgressId, _Target, _Param) ->
    ?set_prog(Power);

%% 竞技场挑战
event(#evt_arena_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 竞技场挑战胜利/失败 X次
event(#evt_arena_fight_result{result = Target}, Role, Label, QuestId, ProgressId, Target, []) ->
    ?add_prog(1);
%% 竞技场上阵精灵挑战胜利/失败 X次
event(#evt_arena_fight_result{result = Result, use_sprite = ?true}, Role, Label, QuestId, ProgressId, Target, [{Result, with_sprite}]) ->
    ?add_prog(1);
event(#evt_arena_fight_result{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 竞技场排名
event(#evt_arena_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso Rank =< Target ->
    ?set_prog(1);
event(#evt_arena_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 竞技场段位
event(#evt_arena_score_lev{score_lev = ScoreLev}, Role, Label, QuestId, ProgressId, Target, _Param) when ScoreLev >= Target ->
    ?set_prog(1);
event(#evt_arena_score_lev{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 竞技场积分
event(#evt_arena_score{score = Score}, Role, Label, QuestId, ProgressId, Target, _Param) when Score >= Target ->
    ?set_prog(1);
event(#evt_arena_score{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 神装副本第一次开启
event(#holy_eqm_frist_open{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_prog(1);

%% 竞技场积分2
event(#evt_arena_score2{score = Score}, Role, Label, QuestId, ProgressId, Target, _Param) when Score >= Target ->
    ?set_prog(1);
event(#evt_arena_score2{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 竞技场使用英雄X次
event(#evt_arena_use_partner{bids = PBids, result = ?COMBAT_RESULT_WIN}, Role, Label, QuestId, ProgressId, 0, [{use, PBid}]) -> %% 只有赢才加
    case lists:member(PBid, PBids) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_arena_use_partner{bids = PBids}, Role, Label, QuestId, ProgressId, 1, [{use, PBid}]) -> %% 不论输赢都会加
    case lists:member(PBid, PBids) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_arena_use_partner{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 挑战剧情副本X次
event(#evt_dungeon_enter{count = Count}, Role, Label, QuestId, ProgressId, _Target, [chapter]) ->
    ?add_prog(Count);
event(#evt_dungeon_enter{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 通关指定剧情副本
event(#evt_dungeon_pass{dungeon_id = DungeonId}, Role, Label, QuestId, ProgressId, DungeonId, [chapter]) ->
    ?add_prog(1);
event(#evt_dungeon_pass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 通关星命塔指定层数
event(#evt_star_tower_floor_pass{}, Role = #role{m_star_tower = #m_star_tower{max_tower = MaxPower}}, Label, QuestId, ProgressId, _Target, []) ->
    ?set_prog(MaxPower);

%% 扫荡剧情副本X次
event(#evt_dungeon_auto{count = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 快速作战X次
event(#evt_dungeon_fast_combat{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 商店购买
event(#evt_exchange{type = Type}, Role, Label, QuestId, ProgressId, _Target, Param) ->
    case Param =:= [] orelse lists:member(Type, Param) of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 指定卡库召唤出X个Y星英雄
event(#evt_recruit{group = Target, partner_infos = PartnerInfo}, Role, Label, QuestId, ProgressId, Target, [{bind_star,NeedStar}]) ->
    case [Star || {_, Star} <- PartnerInfo, Star >= NeedStar] of
        L = [_ | _] -> ?add_prog(length(L));
        _ -> ok
    end;
%% 指定卡库一次召唤出X个Y星英雄
event(#evt_recruit{group = Target, partner_infos = PartnerInfo}, Role, Label, QuestId, ProgressId, Target, [{one_bind_star, NeedStar}]) ->
    case [Star || {_, Star} <- PartnerInfo, Star >= NeedStar] of
        L = [_ | _] -> ?set_prog(length(L));
        _ -> ok
    end;
%% 指定卡库召唤X次
event(#evt_recruit{group = Target, count = Count}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(Count);
%% 召唤X次
event(#evt_recruit{count = Count}, Role, Label, QuestId, ProgressId, 0, _Param) ->
    ?add_prog(Count);
event(#evt_recruit{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 精英召唤一次召唤出X个Y星英雄
event(#evt_elite_recruit_info{partner_infos = PartnerInfo}, Role, Label, QuestId, ProgressId, Target, [{one_bind_star, NeedStar}]) ->
    case [Star || {_, Star} <- PartnerInfo, Star >= NeedStar] of
        L = [_ | _] -> ?set_prog(length(L));
        _ -> ok
    end;

%% 先知殿召唤X次
event(#evt_recruit_high{count = Count}, Role, Label, QuestId, ProgressId, 0, _Param) ->
    ?add_prog(Count);
event(#evt_recruit_high{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 拥有X个好友
event(#evt_friend{}, Role, Label, QuestId, ProgressId, _Target, [num]) ->
    Num = friend:friend_num(Role),
    ?set_prog(Num);
event(#evt_friend{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 拥有X个跨服好友
event(#evt_friend_cluster{}, Role, Label, QuestId, ProgressId, _Target, [num]) ->
    Num = length(friend_lib:cross_friends(Role)),
    ?set_prog(Num);
event(#evt_friend_cluster{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 橙装进阶
event(#evt_eqm_compound{}, Role, Label, QuestId, ProgressId, _Target, _Param)  ->
    ?add_prog(1);

%% 向好友赠送
event(#evt_friend_present{}, Role, Label, QuestId, ProgressId, 0, [])  ->
    ?add_prog(1);
event(#evt_friend_present{base_id = BaseId}, Role, Label, QuestId, ProgressId, BaseId, _Param) ->
    ?add_prog(1);
event(#evt_friend_present{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 好友私聊
event(#evt_friend_sns{}, Role, Label, QuestId, ProgressId, _Target, _Param)  ->
    ?add_prog(1);

%% 拥有X个伙伴
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners, partner_decomposes = DecomPoses}}, Label, QuestId, ProgressId, _Target, []) ->
    PartnerBids = [ Bid || #partner{bid = Bid} <- Partners ],
    AllP = list_util:filter_replicat(PartnerBids ++ DecomPoses),
    ?set_prog(length(AllP));
%% 拥有X个Y级英雄
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{lev, Lev}]) ->
    List = [P || P = #partner{lev = PLev} <- Partners, PLev >= Lev],
    ?set_prog(length(List));
%% 拥有X个突破X级的英雄
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{break_lev, BreakLev}]) ->
    List = [P || P = #partner{break_lev = PBreakLev} <- Partners, PBreakLev >= BreakLev],
    ?set_prog(length(List));
%% 拥有X个大于指定星数英雄
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, 0, [{star, Star}]) ->
    List = [P || P = #partner{star = PStar} <- Partners, PStar >= Star],
    ?set_prog(length(List));
%% 拥有X个指定星数英雄
event(#evt_partner{ext = #{star := Star}}, Role, Label, QuestId, ProgressId, 0, [{bind_star, Star}]) ->
    ?add_prog(1);
%% 拥有X个指定阵营指定星数英雄
event(#evt_partner{ext = #{star := Star, camp_type := CampType}}, Role, Label, QuestId, ProgressId, 0, [{bind_star, Star, CampType}]) ->
    ?add_prog(1);
%% 拥有X个指定星数英雄
event(#evt_partner{ext = #{star := Star}}, Role, Label, QuestId, ProgressId, 0, [{bind_star2, Star}]) ->
    ?add_prog(1);
%% 拥有X个指定阵营指定星数英雄
event(#evt_partner{ext = #{star := Star, camp_type := CampType}}, Role, Label, QuestId, ProgressId, 0, [{bind_star2, Star, CampType}]) ->
    ?add_prog(1);
%% 拥有X个X稀有度英雄
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners, partner_decomposes = DecomPoses}}, Label, QuestId, ProgressId, _Target, [{rare_type, RareType}]) ->
    PartnerBids = [ Bid || #partner{bid = Bid} <- Partners ],
    AllP = list_util:filter_replicat(PartnerBids ++ DecomPoses),
    List =    [  1 || #partner_base_data{rare_type = PRareType} <- [ partner_data:get_base(Bid) || Bid <- AllP], PRareType =:= RareType],
    ?set_prog(length(List));
%% 集齐图书馆XX类型收集的所有英雄
event(#evt_partner{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{pokedex_group, GroupId}]) ->
    GroupL = partner_data:pokedex_group(GroupId),
    List = [Bid || #partner{bid = Bid} <- Partners, lists:member(Bid, GroupL)],
    case GroupL -- List of
        [] ->
            ?set_prog(1);
        _ -> ok
    end;
event(#evt_partner{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% X个英雄都装备Y个Z品质的装备
event(#evt_partner_eqm{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{quality, Quality, Num}]) ->
    EqmNum = case Num =:= 0 of
                 true -> length(?all_partner_eqm_type);
                 _ -> Num
             end,
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
                  Len = length([1 || #item{quality = EqmQuality} <- Eqms, EqmQuality >= Quality]),
                  case Len >= EqmNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?set_prog(Sum);
%% X个英雄全身橙装 + 主神器 + 副神器
event(#evt_partner_eqm{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{artifact, Quality}]) ->
    EqmNum = length(?all_partner_eqm_type),
    Fun = fun(#partner{eqm = Eqms, artifacts = Artifacts}, Acc) ->
                  case lists:keyfind(?partner_artifact_type_1, 1, Artifacts) of
                      Art1 when Art1 =/= false ->
                          case lists:keyfind(?partner_artifact_type_2, 1, Artifacts) of
                              Art2 when Art2 =/= false ->
                                  Len = length([1 || #item{quality = EqmQuality} <- Eqms, EqmQuality >= Quality]),
                                  case Len >= EqmNum of
                                      true -> Acc + 1;
                                      false -> Acc
                                  end;
                              _ -> Acc
                          end;
                      _ -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?set_prog(Sum);
event(#evt_partner_eqm{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 英雄装备精炼
event(#evt_partner_enchant_eqm{count = Count}, Role, Label, QuestId, ProgressId, _Target, []) -> % 装备精炼X次
    ?add_prog(Count);
%% X个英雄全身装备精炼Y级
event(#evt_partner_enchant_eqm{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{lev, Lev}]) ->
    EqmNum = length(?all_partner_eqm_type),
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
                  Len = length([1 || #item{enchant = Enchant} <- Eqms, Enchant >= Lev]),
                  case Len >= EqmNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?set_prog(Sum);
%% 拥有X件Y级装备
event(#evt_partner_enchant_eqm{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{enchant, Lev}]) ->
    Fun = fun(#partner{eqm = Eqms}, Acc) ->
        Len = length([1 || #item{enchant = Enchant} <- Eqms, Enchant >= Lev]),
        Acc + Len
    end,
    Sum = lists:foldl(Fun, 0, Partners),
    ?set_prog(Sum);
event(#evt_partner_enchant_eqm{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 所有英雄总共装备的神器数量
event(#evt_partner_artifact{}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [num]) ->
    Sum = lists:sum([length(Arts) || #partner{artifacts = Arts} <- Partners]),
    ?set_prog(Sum);
event(#evt_partner_artifact{}, Role = #role{p_bag = #package{items = Items}, partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, _Target, [{star, Star}]) ->
    Sum1 = lists:length(lists:flatten([[1 || {_, #item{enchant = Enchant}} <- Arts, Enchant >= Star] || #partner{artifacts = Arts} <- Partners])),
    Sum2 = lists:length([ 1 || #item{type = ?item_type_partner_artiface, enchant = Enchant} <- Items, Enchant >= Star]),
    ?set_prog(Sum1 + Sum2);
event(#evt_partner_artifact{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 符文合成
event(#evt_artifact_compose{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 英雄升级X次
event(#evt_partner_levelup{}, Role, Label, QuestId, ProgressId, _Target, [num]) ->
    ?add_prog(1);
event(#evt_partner_levelup{bid = PBid, lev = Lev}, Role, Label, QuestId, ProgressId, PBid, []) ->  %% 指定英雄升到指定级
    ?set_prog(Lev);
event(#evt_partner_levelup{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 英雄分解
event(#evt_partner_decompose{count = Count}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Count);
event(#evt_partner_decompose{star = StarL}, Role, Label, QuestId, ProgressId, _Target, [{star, Star}]) ->
    Count = lists:sum([S ||S <- StarL, S >= Star]),
    ?add_prog(Count);
event(#evt_partner_decompose{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 英雄装备熔炼
event(#evt_eqm_sell{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 指定频道发言X次
event(#evt_say{channel = Channel}, Role, Label, QuestId, ProgressId, Channel, _Param) ->
    ?add_prog(1);
event(#evt_say{}, _Role, _Label, _QuestId, _ProgressId, _Channel, _Param) ->
    ok;

%% 冒险探索X间未探险的房间
event(#evt_adventure_explore{num = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Num);

%% 冒险掠夺X次
event(#evt_adventure_plunder{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 冒险掠夺获胜/失败 X次
event(#evt_adventure_plunder_result{result = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_adventure_plunder_result{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 进入冒险X层
event(#evt_adventure_goto_floor{id = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_prog(1);
event(#evt_adventure_goto_floor{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 冒险猜拳
event(#evt_adventure_finger_guessing{result = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_adventure_finger_guessing{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 冒险开宝箱X次
event(#evt_adventure_box{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
event(#evt_adventure_box{items = Items}, Role, Label, QuestId, ProgressId, _Target, [{artifact, Id}]) ->
    case [1 || {ItemId, _} <- Items, ItemId =:= Id] of
        [_ | _] ->
            ?add_prog(1);
        _ -> ok
    end;
event(#evt_adventure_box{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 冒险答题全对X次
event(#evt_adventure_answer_all_right{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 冒险击杀小怪X次
event(#evt_adventure_kill_mon{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 挑战个人Boss X次
event(#evt_boss_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 个人Boss战斗结果（击败/被击败） X次
event(#evt_boss_fight_result{boss_id = Target, result = Result}, Role, Label, QuestId, ProgressId, Target, [{combat_result, Result}]) ->
    ?add_prog(1);
event(#evt_boss_fight_result{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 挑战世界Boss X次
event(#evt_world_boss_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 参与女神试炼
event(#evt_valentine_boss{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 击杀世界Boss的最后一击
event(#evt_world_boss_fight_ko{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 星命占卜X次
event(#evt_star_divination{count = Count}, Role, Label, QuestId, ProgressId, 0, _Param) -> % 任意类型
    ?add_prog(Count);
event(#evt_star_divination{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 星命塔通关X次
event(#evt_star_tower_pass{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
event(#evt_star_tower_pass{}, Role, Label, QuestId, ProgressId, _Target, [all]) ->
    case star_tower:tower(Role) =:= star_tower_data:max_tower() of
        true -> ?set_prog(1);
        _ -> ok
    end;
event(#evt_star_tower_pass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 命格变化
event(#evt_star_natal{}, Role = #role{m_star = #m_star{star_list = StarList}}, Label, QuestId, ProgressId, _Target, [set_num]) -> %% 装备X套命格
    Num = length(?all_star_natal_type),
    Sum = length([1 || #star{natals = Natals} <- StarList, length(Natals) >= Num]),
    ?set_prog(Sum);
event(#evt_star_natal{}, Role = #role{m_star = #m_star{star_list = StarList}}, Label, QuestId, ProgressId, _Target, [{set_quality_num, Quality}]) -> %% 装备X套Y品质的命格
    NatalNum = length(?all_star_natal_type),
    Fun = fun(#star{natals = Natals}, Acc) ->
                  Len = length([1 || #item{quality = ItemQ} <- Natals, ItemQ >= Quality]),
                  case Len >= NatalNum of
                      true -> Acc + 1;
                      false -> Acc
                  end
          end,
    Sum = lists:foldl(Fun, 0, StarList),
    ?set_prog(Sum);
event(#evt_star_natal{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% X个红色命格升星到X星
event(#evt_star_natal_level_up{natal = #item{quality = ItemQ, enchant = Enchant}}, Role, Label, QuestId, ProgressId, _Target, [{natal, Quality, Star}]) when ItemQ =:= Quality andalso Enchant >= Star ->
    ?add_prog(1);
event(#evt_star_natal_level_up{}, Role = #role{m_star = #m_star{star_list = StarList}}, Label, QuestId, ProgressId, _Target, [{lev, StarLev}])  ->
    Fun = fun(#star{natals = Natals}, Acc) ->
        Len = length([1 || #item{enchant = Enchant} <- Natals, Enchant >= StarLev]),
        Acc + Len
    end,
    Sum = lists:foldl(Fun, 0, StarList),
    ?set_prog(Sum);
event(#evt_star_natal_level_up{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 星命升级
event(#evt_star_level_up{}, Role = #role{m_star = #m_star{star_list = StarList}}, Label, QuestId, ProgressId, _Target, [{lev, Lev}]) -> % X套星命升级到Y级
    Sum = length([1 || #star{lev = StarLev} <- StarList, StarLev >= Lev]),
    ?set_prog(Sum);
event(#evt_star_level_up{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 挑战帮会副本X次
event(#evt_guild_dun_fight{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意Boss
    ?add_prog(Count);

%% 帮会副本Boss最后一击
event(#evt_guild_dun_fight_ko{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意Boss
    ?add_prog(1);

%% 公会副本中，单场战斗累计造成X伤害
event(#evt_guild_dun_damage{dps = Dps}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意Boss
    ?set_prog(Dps);

%% 帮会捐献X次
event(#evt_guild_donate{}, Role, Label, QuestId, ProgressId, 0, _Param) -> % 任意类型
    ?add_prog(1);
event(#evt_guild_donate{type = Target}, Role, Label, QuestId, ProgressId, Target, _Param) -> % 指定类型
    ?add_prog(1);
event(#evt_guild_donate{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;
%% 联盟捐献总计消耗X资产
event(#evt_guild_donate_expend{loss = Loss}, Role, Label, QuestId, ProgressId, Target, [{item,AssetsId}]) ->
    case list_util:keyfind(AssetsId, Loss, 0) of
        Num when Num > 0 ->
            ?add_prog(Num);
        _ -> ok
    end;

%% 帮会技能升级
event(#evt_guild_skill{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 加入帮会
event(#evt_guild_join{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(1);

%% 金币市场购买
event(#evt_market_gold_buy{}, Role, Label, QuestId, ProgressId, 0, []) -> % 购买一次商品
    ?add_prog(1);
event(#evt_market_gold_buy{price = Price}, Role, Label, QuestId, ProgressId, _Target, [price]) -> % 消耗X金币
    ?add_prog(Price);
event(#evt_market_gold_buy{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 金币市场卖出
event(#evt_market_coin_sold{num = Num}, Role, Label, QuestId, ProgressId, _Target, [num]) -> % 卖出XX件物品
    ?add_prog(Num);
event(#evt_market_coin_sold{price = Price}, Role, Label, QuestId, ProgressId, _Target, [price]) -> % 赚取XX金币
    ?add_prog(Price);
event(#evt_market_coin_sold{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 银市出售
event(#evt_market_silver_sold{assets = AssetsList}, Role, Label, QuestId, ProgressId, _Target, [{assets, ALabel}]) -> % 银市收益
    Sum = lists:sum([Val || {AssetsLabel, Val} <- AssetsList, ALabel =:= AssetsLabel]),
    ?add_prog(Sum);
event(#evt_market_silver_sold{sold_items = Items}, Role, Label, QuestId, ProgressId, _Target, [num]) -> % 出售道具数量
    Sum = lists:sum([Num || #market_silver_draw_item{num = Num} <- Items]),
    ?add_prog(Sum);
event(#evt_market_silver_sold{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 银市购买
event(#evt_market_silver_buy{price = Price}, Role, Label, QuestId, ProgressId, _Target, [price]) -> % 消耗XX银币
    ?add_prog(Price);
event(#evt_market_silver_buy{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 开启X个阵法
event(#evt_formation_open{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 阵法达到Y级
event(#evt_formation_level_up{lev = FLev}, Role = #role{m_formation = #m_formation{list = List}}, Label, QuestId, ProgressId, _Target, [{lev, Lev}]) when FLev >= Lev ->
    Len = length([1 || {_Type, CurLev, _Exp} <- List, CurLev >= Lev]),
    ?set_prog(Len);
event(#evt_formation_level_up{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 发联盟红包
event(#evt_guild_mem_red_packet_send{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);
event(#evt_guild_red_packet_reward{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);
event(#evt_guild_redpacket_best{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

event(#evt_guild_mem_red_packet_price{max_val = Val, assets = Assets}, Role, Label, QuestId, ProgressId, _Target, [{item, Id}]) ->
    case item_data:assets_atom2code(Assets) of
        Id -> ?add_prog(Val);
        _ -> ok
    end;
event(#evt_guild_mem_red_packet_price{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 帮会副本加buff
event(#evt_guild_dun_buff{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 参与X次无尽试炼
event(#evt_endless_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 通过X关无尽试炼
event(#evt_endless_pass{round = Round}, Role, Label, QuestId, ProgressId, 0, _Param) ->
    ?set_prog(Round);
event(#evt_endless_pass{round = Round}, Role, Label, QuestId, ProgressId, Target, _Param) when Round >= Target ->
    ?set_prog(1);
event(#evt_endless_pass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 无尽试炼派遣X次
event(#evt_endless_appoint{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 参与X次宝石副本
event(#evt_dungeon_stone_fight{}, Role, Label, QuestId, ProgressId, 0, _Param) ->
    ?add_prog(1);
event(#evt_dungeon_stone_fight{type = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_dungeon_stone_fight{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与X次帮会远航
event(#evt_shipping{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
event(#evt_shipping{quality = Quality}, Role, Label, QuestId, ProgressId, _Target, [NeedQuality]) ->
    case Quality >= NeedQuality of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 参与X次帮会远航
event(#evt_shipping_refresh{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 帮会战获得前X名
event(#evt_guild_war_top{rank = Rank}, Role, Label, QuestId, ProgressId, _Target, [NeedQuality]) ->
    case Rank>0 andalso Rank =< NeedQuality of
        true -> ?add_prog(1);
        _ -> ok
    end;
%% 参与X次帮会战
event(#evt_guild_war_join{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
%% 参与X次帮会战
event(#evt_guild_war_join_and_win{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);

%% 参与X次雇佣萌兽
event(#evt_escort_enter{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);

%% 参与X次萌兽雇佣
event(#evt_escort_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 神秘商店购买X次
event(#evt_mystery_buy{type = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_mystery_buy{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 圣器总阶数
event(#evt_hallows_all_step{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    AllStep = hallows_lib:get_all_step(Role),
    ?set_prog(AllStep);

%% 圣器解锁
event(#evt_hallows_activate{}, Role = #role{m_hallows = #m_hallows{hallows_list = List}}, Label, QuestId, ProgressId, _Target, [num]) ->
    Count = length(List),
    ?set_prog(Count);
event(#evt_hallows_activate{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 圣器等级
event(#evt_hallows_step{}, Role = #role{m_hallows = #m_hallows{hallows_list = List}}, Label, QuestId, ProgressId, _Target, _Param) ->
    MaxSteps = [Step || #hallows{step = Step} <- List],
    MaxStep = case MaxSteps =:= [] of
                true -> 0;
                _ -> lists:max(MaxSteps)
              end,
    ?set_prog(MaxStep);

%% 抽奖X次数
event(#evt_dial{}, Role = #role{m_dial = #m_dial{info = Info}}, Label, QuestId, ProgressId, _Target, [all]) ->
    Count = lists:sum([N||#dial_info{count = N}<- Info]),
    ?set_prog(Count);
event(#evt_dial{count = Count}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Count);
event(#evt_dial{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 圣器精华消耗
event(#evt_loss_hallows_essence{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(Count);

%% 参与X次帮会战
event(#evt_guild_war{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 伙伴升星X次
event(#evt_partner_star{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 伙伴融合升星X次
event(#evt_partner_star_up{star = Star}, Role, Label, QuestId, ProgressId, Target, _Param) when Star >= Target->
    ?add_prog(1);
event(#evt_partner_star_up{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 伙伴融合升星X次
event(#evt_add_new_partner_bi_bid{bid = Bid, star = Star}, Role, Label, QuestId, ProgressId, Bid, [{star, Star}]) ->
    ?add_prog(1);
event(#evt_add_new_partner_bi_bid{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与X次远征
event(#evt_expedition_fight{count = Count}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(Count);
%% 通关远征X关
event(#evt_expedition_fight{round = Round}, Role, Label, QuestId, ProgressId, Target, [pass]) when Round >= Target->
    ?add_prog(1);
%% 累计通关X次远征Y模式Z关卡
event(#evt_expedition_fight{round = Round, difficulty = Diff}, Role, Label, QuestId, ProgressId, Target, [{expedition_difficulty, Diff2, Round}]) when Diff >= Diff2 ->
    ?add_prog(1);
event(#evt_expedition_fight{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 远征打开宝箱
event(#evt_expedition_open_box{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 参与X次元素神殿
event(#evt_element_temple_pass{}, Role, Label, QuestId, ProgressId, _Target, []) ->
    ?add_prog(1);
%% 通关元素神殿X关
event(#evt_element_temple_pass{round = Round}, Role, Label, QuestId, ProgressId, Target, [pass]) when Round >= Target->
    ?add_prog(1);
%% 全通关元素神殿X关
event(#evt_element_temple_pass{round = Round}, Role, Label, QuestId, ProgressId, Target, [{five_dept_pass}]) when Round >= Target->
    ElementTemplePassInfo = var:get_var(Role, other, ?var_other_element_temple_pass, [{1, 0}, {2, 0}, {3, 0}, {4, 0}, {5, 0}]),
    case [PassInfo || {_, PassInfo} <- ElementTemplePassInfo, PassInfo < Target] of
        [] -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_element_temple_pass{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ok;
%% 在冠军赛进入32强
event(#evt_element_temple_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso  Rank =< Target ->
    ?add_prog(1);
event(#evt_element_temple_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与X次星河
event(#evt_primus_fight{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 击败冒险BOSS X次
event(#evt_adventure_boss_fight_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 英雄进阶 X次
event(#evt_partner_advance{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 开启X个冒险宝箱
event(#evt_adventure_treasure_open{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 冒险商店购买X次
event(#evt_adventure_trade_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 装备锻造X次
event(#evt_equipment_compound{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

event(#evt_partner_add_new{star = Star}, Role = #role{partner_bag = #partner_bag{partner_list = Partners}}, Label, QuestId, ProgressId, 0, [{bind_star, Star}]) ->
    ?add_prog(1);
event(#evt_partner_add_new{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 冒险使用道具X次
event(#evt_adventure_item_expend_count{}, Role, Label, QuestId, ProgressId, _Target, []) -> % 任意类型
    ?add_prog(1);
event(#evt_adventure_item_expend_count{id = Skill}, Role, Label, QuestId, ProgressId, _Target, [Skill]) -> % 任意类型
    ?add_prog(1);
event(#evt_adventure_item_expend_count{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) -> % 任意类型
    ok;

%% 冒险使用某英雄X次
event(#evt_adventure_use_partner{bids = PBids}, Role, Label, QuestId, ProgressId, _Target, [{use, PBid}]) ->
    case lists:member(PBid, PBids) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_adventure_use_partner{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 神器强化X次
event(#evt_hallows_step_intensify{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 符文重铸出拥有指定技能的符文
event(#evt_artifact_recast_skills{skills = Skills1}, Role, Label, QuestId, ProgressId, _Target, [{skill, Skills}]) -> % 任意类型
    case [Id || Id <- Skills, not lists:member(Id, Skills1)] == [] of
        true -> ?add_prog(1);
        _ -> ok
    end;
%% 符文重铸X次
event(#evt_artifact_recast{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 合成X品质符文Y次
event(#evt_artifact_compose_quality{}, Role, Label, QuestId, ProgressId, _Target, []) -> % 任意类型
    ?add_prog(1);
event(#evt_artifact_compose_quality{id = ItemId}, Role, Label, QuestId, ProgressId, _Target, [ItemId]) -> % 任意类型
    ?add_prog(1);
event(#evt_artifact_compose_quality{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) -> %
    ok;

%% 合成X品质符文Y次
event(#evt_expedition_fight_count{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 制作元宵X个
event(#evt_holiday_make_dumplings{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 完成X层冒险
event(#evt_adventure_floor_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 参加X次跨服天梯
event(#evt_cross_server_ladder{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 参加X次冠军赛押注
event(#evt_championships_bet{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 在冠军赛押注中压中X次
event(#evt_championships_bet_win{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 在冠军赛押注中压中X次
event(#evt_championships_bet_cont_win{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(Count);

%% 在同一季冠军赛押注中连续压中X次
event(#evt_championships_bet_cont_win_day{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog2(Count);

%% 在冠军赛进入32强
event(#evt_championships_32{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(1);

%% 在冠军赛进入32强
event(#evt_championships_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso  Rank =< Target ->
    ?add_prog(1);
event(#evt_championships_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 精英赛达到段位
event(#evt_arena_elite_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank >= Target ->
    ?set_prog(1);
event(#evt_arena_elite_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 精英赛连胜X次
event(#evt_arena_elite_cont_win{count = Count}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_prog(Count);

%% 精英赛胜利X次
event(#evt_arena_elite_win_count{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 精英赛参与王者赛/常规赛X次
event(#evt_arena_elite_champion{combat_type = CombatType}, Role, Label, QuestId, ProgressId, Target, [{combat_type, CombatType}]) ->
    ?add_prog(1);
event(#evt_arena_elite_champion{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 精英赛结算时段位达到X
event(#evt_arena_elite_end_lev{lev = Lev}, Role, Label, QuestId, ProgressId, Target, [{lev, NeedLev}]) when Lev >= NeedLev ->
    ?add_prog(1);
event(#evt_arena_elite_end_lev{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 精英赛结算时排名达到X
event(#evt_arena_elite_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso  Rank =< Target ->
    ?add_prog(1);
event(#evt_arena_elite_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 天梯赛排名
event(#evt_sky_ladder_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso Rank =< Target ->
    ?set_prog(1);
event(#evt_sky_ladder_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 天梯赛排名
event(#evt_sky_ladder_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso Rank =< Target ->
    ?add_prog(1);
event(#evt_sky_ladder_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 天梯赛累计获胜
event(#evt_sky_ladder_win{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 参与活动BOSS
event(#evt_fight_holiday_boss{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 通关某个活动BOSS
event(#evt_pass_holiday_boss{id = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_prog(1);
event(#evt_pass_holiday_boss{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 活动BOSS满足积分
event(#evt_holiday_boss_get_score{}, Role = #role{m_holiday_boss = #m_holiday_boss{score = Score}}, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_prog(Score);

%% 参与活动BOSS
event(#evt_fight_holiday_boss_new{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 通关某个活动BOSS
event(#evt_pass_holiday_boss_new{id = Target, difficulty = Difficulty}, Role, Label, QuestId, ProgressId, Target, [{difficulty, TarDifficulty}]) when Difficulty >= TarDifficulty->
    ?set_prog(1);
event(#evt_pass_holiday_boss_new{id = Target}, Role, Label, QuestId, ProgressId, Target, []) ->
    ?set_prog(1);
event(#evt_pass_holiday_boss_new{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 预览新英雄
event(#evt_recruit_trial_partner{bid = Bid}, Role, Label, QuestId, ProgressId, _Target, [Bid]) -> % 任意类型
    ?add_prog(1);
event(#evt_recruit_trial_partner{}, Role, Label, QuestId, ProgressId, _Target, []) -> % 任意类型
    ?add_prog(1);
event(#evt_recruit_trial_partner{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 录像管点赞
event(#evt_replay_hall_like{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 分享自己录像
event(#evt_replay_share{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 分享成长之路
event(#evt_grow_share{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 分享荣誉墙
event(#evt_honor_share{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 观看录像
event(#evt_replay_hall_watch{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 进入家园
event(#evt_enter_home{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 访问别人家园
event(#evt_visit_home{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 点赞别人
event(#evt_worship{type = Target}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);
event(#evt_worship{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) -> % 任意类型
    ok;

%% 收集家园币
event(#evt_gain_home_coin{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 家园起名
event(#evt_rename_home{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 舒适度
event(#evt_home_soft{soft = Soft}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(Soft);

%% 给萌宠准备食物
event(#evt_home_pet_set_items{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 进入矿战
event(#evt_enter_adventure_mine{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 部署矿战防守阵容
event(#evt_mine_save_defense{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 购买矿工
event(#evt_mine_buy_miner{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 掠夺他人矿脉
event(#evt_mine_combat{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 占领矿脉
event(#evt_mine_owned{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 神器精炼
event(#evt_hallows_refine{lev = Lev}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(Lev);

%% 学院试炼关卡参与X次
event(#evt_term_beigns_order{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 学院试炼关卡通关第X难度
event(#evt_term_beigns_win_order{difficulty = Diff}, Role, Label, QuestId, ProgressId, _Target, [{difficulty, Diff2}]) when Diff >= Diff2 -> % 任意类型
    ?add_prog(1);
event(#evt_term_beigns_win_order{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) -> % 任意类型
    ok;

%% 学院试炼提交X份试卷
event(#evt_term_beigns_paper{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(Count);

%% 学院试炼挑战X次Boss
event(#evt_term_beigns_boss{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 新增N个好友
event(#evt_add_friend{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 精灵商店购买N次
event(#evt_mystery_mall_buy{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 神装祈祷N次
event(#evt_holy_eqm_lottery{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 神装洗练N次
event(#evt_holy_eqm_ref{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 超凡段位赛挑战N次
event(#evt_arena_elite_combat_count{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 天界副本战斗胜利或扫荡N次
event(#evt_dun_heaven_win{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 元素圣殿战斗胜利或扫荡N次
event(#evt_element_temple_win{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 完成英雄副本N次
event(#evt_partner_dungeon_stone_win{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 先知英雄转换N次
event(#evt_recruit_convert{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 领取N次挂机奖励
event(#evt_get_hook_count{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 周冠军赛竞猜N次
event(#evt_arena_cluster_champion_bet{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 获得N个友情点
event(#evt_get_friend_point{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 获得N个钻石
event(#evt_get_gold{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 使用流星弹道具N次
event(#evt_petard_meteor{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 使用礼花炮道具N次
event(#evt_petard_firework{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 发送N个红包
event(#evt_petard_send_red_packet{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 抢到N个其他玩家发的红包
event(#evt_petard_red_packet{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 贡献N点全服花火热度（即计算个人花火积分即可）
event(#evt_petard_score{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 燃放N次烟花（包括大小）
event(#evt_use_petard{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 捐献N点甜蜜贡献
event(#evt_donate_sweet_score{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 进行N次普通召唤
event(#evt_normal_recruit{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 进行N次精英召唤
event(#evt_elite_recruit{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 进行N次精灵抽奖
event(#evt_sprite_lottery{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 进行N次活动召唤
event(#evt_recruit_lottery{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 获得指定精灵
event(#evt_appoint_sprite{bids = PBids}, Role, Label, QuestId, ProgressId, _Target, [PBid]) ->
    case lists:keymember(PBid, 1, PBids) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_appoint_sprite{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 将指定精灵合成到N星(获得指定N星精灵)N次
event(#evt_appoint_sprite_compound{bids = PBids}, Role, Label, QuestId, ProgressId, _Target, [PBid]) ->
    case lists:member(PBid, PBids) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_appoint_sprite_compound{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 使用指定精灵参与竞技场N次(精灵升级会换一个物品bid)
event(#evt_arena_use_sprite{bids = PBids, result = ?COMBAT_RESULT_WIN}, Role, Label, QuestId, ProgressId, 0, [{sprite_bid, PBidList}]) -> %% 只有赢才加
    Fun = fun(Bid) ->
        lists:member(Bid, PBids)
    end,
    case lists:any(Fun, PBidList) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_arena_use_sprite{bids = PBids}, Role, Label, QuestId, ProgressId, 1, [{sprite_bid, PBidList}]) -> %% 不论输赢都会加
    Fun = fun(Bid) ->
        lists:member(Bid, PBids)
          end,
    case lists:any(Fun, PBidList) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_arena_use_sprite{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 组队竞技场队伍累计胜利N次
event(#evt_arena_team_win{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 作为队长参与组队竞技场挑战N次
event(#evt_arena_team_leader_join{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 组队竞技场仅用己方前两位出站的选手就击败了对方全部选手累计N次
event(#evt_arena_team_two_win{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 累计获得组队竞技场赛季结算前5名N次
event(#evt_arena_team_season_five{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 获得组队竞技场赛季结算第1名N次
event(#evt_arena_team_season_one{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 组队竞技场队伍一场战斗赢两队
event(#evt_arena_team_double_kill{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 作为队伍首个出战的选手击败对方全部三位选手累计N次
event(#evt_arena_team_first{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 作为队伍最后出战的选手击败对方全部三位选手累计N次
event(#evt_arena_team_last{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 组队竞技场创建队伍N次
event(#evt_arena_team_season_found_team{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 参与组队竞技场挑战N次
event(#evt_arena_team_join{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 被对手挑战并防守成功N次
event(#evt_arena_team_defense_success{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 挑战公会秘境N次
event(#evt_guild_secret_area_combat{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 战胜战力高于自身xx万的玩家x次
event(#evt_combat_pvp_over{atk_power = APower, def_power = DPower, result = Result}, Role, Label, QuestId, ProgressId, _Target, [{power_less, DiffPower}]) ->
    case DPower > (APower + DiffPower) andalso Result == ?COMBAT_RESULT_WIN of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 满血战胜战力不低于自身的玩家x次
event(#evt_combat_pvp_over{atk_power = APower, def_power = DPower, result = Result, hp_info = HpList}, Role, Label, QuestId, ProgressId, _Target, [{power_hpmax_less, DiffPower}]) ->
    case (APower  + DiffPower) =< DPower andalso Result == ?COMBAT_RESULT_WIN of
        true ->
            case [Pos || {Pos, Hp, HpMax} <- HpList, Hp < HpMax] of
                [] -> ?add_prog(1);
                _ -> ok
            end;
        _ -> ok
    end;

%% 任意英雄一次性击杀X个敌方英雄
event(#evt_combat_pvp_over{kill_info = KillInfo}, Role, Label, QuestId, ProgressId, _Target, [{overkill_less, Num}]) ->
    case [NumT || NumT <- KillInfo, NumT >= Num] of
        L = [_|_] -> ?add_prog(length(L));
        _ -> ok
    end;

%% X回合战胜战力高于自身的玩家X次
event(#evt_combat_pvp_over{atk_power = APower, result = Result, def_power = DPower, round = Round}, Role, Label, QuestId, ProgressId, _Target, [{win_round_less, Limit}]) ->
    case DPower > APower andalso Round =< Limit of
        true when Result == ?COMBAT_RESULT_WIN -> ?add_prog(1);
        _ -> ok
    end;

%% 1回合内控制对方玩家X个以上的英雄
event(#evt_combat_pvp_over{dizzy_info = Nums}, Role, Label, QuestId, ProgressId, _Target, [{control_num, Limit}]) ->
    case [NumT || NumT <- Nums, NumT >= Limit] of
        L = [_|_] -> ?add_prog(length(L));
        _ -> ok
    end;

%% 己方存活英雄少于敌方X个的情况下获胜
event(#evt_combat_pvp_over{max_num_diff = Num}, Role, Label, QuestId, ProgressId, _Target, [{hero_num_less, Limit}]) ->
    case Num >= Limit of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 累计被神器眩晕X次
event(#evt_combat_pvp_over{halo_dizzy_num = Num}, Role, Label, QuestId, ProgressId, _Target, [{hallows_hammer, _Limit}]) ->
    case Num > 0 of
        true -> ?add_prog(Num);
        _ -> ok
    end;

%% 单场累计造成到x点灼烧伤害
event(#evt_combat_over{continue_hurt = ContinueHurt, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{continue_hurt, NoTypes, DotType, Limit}]) ->
    Num = list_util:keyfind(DotType, ContinueHurt, 0),
    case Num >= Limit andalso not lists:member(CombatType, NoTypes) of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 单场累计复活X次
event(#evt_combat_over{revive_info = ReviveInfo, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{revive_count, NoTypes, Type, Limit}]) ->
    Num = list_util:keyfind(Type, ReviveInfo, 0),
    case Num >= Limit andalso not lists:member(CombatType, NoTypes) of
        true -> ?add_prog(1);
        _ -> ok
    end;

%% 任意一位英雄的单场伤害超过x万
event(#evt_combat_over{hurt_statistics_a = HurtInfo, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{hurt, NoTypes, Limit}]) ->
    case [Hurt || {_, Hurt} <- HurtInfo, Hurt >= Limit] == [] orelse lists:member(CombatType, NoTypes) of
        false -> ?add_prog(1);
        _ -> ok
    end;

%% 任意一位英雄的单场治疗超过x万
event(#evt_combat_over{curt_statistics_a = CurtInfo, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{curt, NoTypes, Limit}]) ->
    case [Curt || {_, Curt} <- CurtInfo, Curt >= Limit] == [] orelse lists:member(CombatType, NoTypes) of
        false -> ?add_prog(1);
        _ -> ok
    end;

%% 单场战斗累计闪避攻击x次
event(#evt_combat_over{dodge_count = DodCount, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{dodge_count, NoTypes, Limit}]) ->
    case DodCount < Limit orelse lists:member(CombatType, NoTypes) of
        false -> ?add_prog(1);
        _ -> ok
    end;

%% 单个英雄身上存在x层灼烧Buff
event(#evt_combat_over{max_fire_num = FireNum, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{fire_buff_num, NoTypes, Limit}]) ->
    case FireNum < Limit orelse lists:member(CombatType, NoTypes) of
        false -> ?add_prog(1);
        _ -> ok
    end;

%% 使用神器累计造成x次击杀
event(#evt_combat_over{halo_kill_num = KillNum, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{halo_kill_num, NoTypes}]) ->
    case lists:member(CombatType, NoTypes) of
        false -> ?add_prog(KillNum);
        _ -> ok
    end;

%% 使用精灵累计造成x次击杀
event(#evt_combat_over{sprite_kill_num = KillNum, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{sprite_kill_num, NoTypes}]) ->
    case lists:member(CombatType, NoTypes) of
        false -> ?add_prog(KillNum);
        _ -> ok
    end;

%% 使用反伤累计造成x次击杀
event(#evt_combat_over{anti_kill_num = KillNum, combat_type = CombatType}, Role, Label, QuestId, ProgressId, _Target, [{anti_kill_num, NoTypes}]) ->
    case lists:member(CombatType, NoTypes) of
        false -> ?add_prog(KillNum);
        _ -> ok
    end;

%% 完美通关天界副本前X章
event(#evt_dun_heaven_perfectpass{chapter_id = ChatperId}, Role, Label, QuestId, ProgressId, Target, []) when Target >= ChatperId ->
    case dungeon_heaven_lib:is_perfect_over(Role, Target) of
        true -> ?add_prog(1);
        _ -> ok
    end;
event(#evt_dun_heaven_perfectpass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 跨服竞技场累计获胜X场
event(#evt_arena_cluster_win{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 战斗中累计触发X次天平模式
event(#evt_combat_balance{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 周冠军赛发弹幕
event(#evt_cluster_champion_sub_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 周冠军赛参与
event(#evt_cluster_champion_join{}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?add_prog(1);

%% 跨服竞技场结算时排名达到X
event(#evt_arena_cluster_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank > 0 andalso  Rank =< Target ->
    ?add_prog(1);
event(#evt_arena_cluster_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 累计领悟10个初级技能
event(#evt_partnerskill_learn{lev = Lev}, Role, Label, QuestId, ProgressId, Target, [{skill_lev,Lev}]) ->
    ?add_prog(1);
event(#evt_partnerskill_learn{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与一次跨服冠军赛
event(#evt_cluster_championships_takepartin{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 参与一次巅峰冠军赛
event(#evt_peak_championships_takepartin{}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_prog(1);

%% 周冠军赛累计进入x次前x强
event(#evt_cluster_championships_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_prog(1);
event(#evt_cluster_championships_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 周冠军赛累计进入x次前x强
event(#evt_peak_championships_end_rank{rank = Rank}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_prog(1);
event(#evt_peak_championships_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 在同一季周冠军赛押注中连续压中X次
event(#evt_cluster_championships_bet_cont_win_day{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog2(Count);

%% 在同一季巅峰冠军赛押注中连续压中X次
event(#evt_peak_championships_bet_cont_win_season{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog2(Count);

%% 萌宠收藏中不同的珍品数达到X个
event(#evt_get_speciality{}, Role = #role{m_home_pet = #m_home_pet{acc_items = AccItems}}, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    Num = length(AccItems),
    ?set_prog(Num);

%% 萌宠旅行时长累计达到X小时
event(#evt_travel_time{}, Role = #role{m_home_pet = #m_home_pet{acc_out_time = AccOutTime}}, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    Time = util:floor((AccOutTime / 60) / 60),
    ?set_prog(Time);

%% 萌宠旅行累计带回红色家具n件
event(#evt_get_furniture{num = Num}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Num);

%% 进行一次魔液炼金
event(#evt_extract_start{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 收取魔液
event(#evt_extract_award{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 石碑升级
event(#evt_resonate_levup{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 进行一次精灵融合
event(#evt_sprite_compound{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 孵化X个蛋蛋
event(#evt_sprite_hatch{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 加速X个蛋蛋
event(#evt_sprite_hatch_expedite{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 上阵1个精灵
event(#evt_sprite_set_pos{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 古树复苏等级达到X级
event(#evt_sprite_tree{}, Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev}}, Label, QuestId, ProgressId, _Target, [lev]) -> % 任意类型
    ?set_prog(Lev);
%% 古树复苏等级提升X级
event(#evt_sprite_tree{}, Role = #role{m_sprite_tree = #m_sprite_tree{lev = Lev}}, Label, QuestId, ProgressId, _Target, [lev_up]) -> % 任意类型
    ?add_prog(1);

%% 进入大富翁活动地图
event(#evt_enter_monopoly{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?set_prog(1);

%% 指定地图达到探索度
event(#evt_monopoly_develop{stage_id = MapId, develop = Develop}, Role, Label, QuestId, ProgressId, MapId, _Param) -> % 任意类型
    ?set_prog(Develop);
event(#evt_monopoly_develop{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 使用骰子
event(#evt_monopoly_dice{type = Type}, Role, Label, QuestId, ProgressId, Type, _Param) -> % 任意类型
    ?add_prog(1);
event(#evt_monopoly_dice{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与BOSS
event(#evt_monopoly_dungeon{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 参与BOSS
event(#evt_monopoly_kill_boss{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 进入位面探险
event(#evt_enter_secret_dun{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 位面探险击杀守卫
event(#evt_enter_secret_kill_monster{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 位面探险击杀守卫
event(#evt_enter_secret_kill_monster2{count = Count}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(Count);

%% 遇到一个复活神坛
event(#evt_enter_secret_reply{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 成功雇佣一个英雄
event(#evt_enter_secret_loan{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 获取探险宝箱
event(#evt_enter_secret_treasure{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 位面探险通关
event(#evt_enter_secret_pass{dun_id = DunId}, Role, Label, QuestId, ProgressId, _Target, [{dun_id, DataDunId}]) -> % 任意类型
    case DunId =:= DataDunId of
        true ->
            ?add_prog(1);
        _ ->
            ok
    end;

%% 位面改版通关
event(#evt_planes_pass{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%% 位面改版击杀守卫
event(#evt_planes_kill_guard{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  参与年兽活动
event(#evt_enter_nian{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  挑战小年兽
event(#evt_nian_fight_monster{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  挑战大年兽
event(#evt_nian_fight_big_monster{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  获得红包
event(#evt_nian_red_packet{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  获得放烟花
event(#evt_nian_firework{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  挑战金色年兽
event(#evt_nian_fight_gold_monster{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);


%%  获得X个永久皮肤
event(#evt_skin{}, Role = #role{partner_bag = #partner_bag{partner_skins = PartnerSkins}}, Label, QuestId, ProgressId, _Target, _Param) ->
    Num = length([1 || #partner_skin{end_time = 0} <- PartnerSkins]),
    ?set_prog(Num);

%%  8日目标领取第x日奖励
event(#evt_login_days_reward{day = Day}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    case Day =:= Target of
        true ->
            ?add_prog(1);
        _ ->
            ok
    end;

%%  活动组队竞技场进入场景
event(#evt_enter_holiday_arena_team{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  活动组队竞技场完成段位提升
event(#evt_holiday_arena_team_lev_up{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  活动组队竞技场组队
event(#evt_holiday_arena_team_join_team{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  活动组队竞技场挑战N次
event(#evt_holiday_arena_team_combat_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);

%%  活动组队获得胜利N次
event(#evt_holiday_arena_team_combat_win_count{}, Role, Label, QuestId, ProgressId, _Target, _Param) -> % 任意类型
    ?add_prog(1);


%% 成长之路任务触发
%% 战力达到X万
event(#r_evt_power{power = Power, cache = Cache}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?set_room_prog(Power);

event(#r_evt_role_lev{cache = OldCache}, Role = #role{lev = Lev}, Label, QuestId, ProgressId, _Target, _Param) ->
    Cache = OldCache#{role_lev => integer_to_binary(Lev)},
    ?set_room_prog(Lev);

event(#r_evt_hero_compose{cache = OldCache = #{bid := Bid, star := NeedStar}}, Role, Label, QuestId, ProgressId, _Target, [{bind_star,NeedStar}]) ->
    #partner_base_data{name = HeroName} = partner_data:get_base(Bid),
    Cache = OldCache#{hero_name => HeroName},
    ?add_room_prog(1);
event(#r_evt_hero_compose{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 通关指定无尽试炼关卡
event(#r_evt_endless_pass{round = Round, cache = OldCache}, Role, Label, QuestId, ProgressId, Target, _Param) when Round >= Target ->
    Cache = OldCache#{end_less_dun_number => integer_to_binary(Round)},
    ?add_room_prog(1);
event(#r_evt_endless_pass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 关注达到X人
event(#r_evt_room_liked{cache = Cache = #{room_like_role_number := NFanseNum}}, Role = #role{id = RoleId}, Label, QuestId, ProgressId, Target, _Param) when NFanseNum >= Target ->
    ?add_room_prog(1);

%% 关注达到X人
event(#r_evt_room_liked{}, _Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ok;

%% 获得第X个X星英雄
event(#r_evt_partner_get{cache = OldCache = #{bid := Bid, star := Star}}, Role, Label, QuestId, ProgressId, _Target, [{bind_star, Star}]) ->
    #partner_base_data{name = HeroName} = partner_data:get_base(Bid),
    Cache = OldCache#{hero_name => HeroName},
    ?add_room_prog(1);
event(#r_evt_partner_get{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 参与X次星河神殿挑战成功
event(#r_evt_primus_first_fight_pass{rank = Rank, cache = OldCache}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    #{name := PName} = primus_data:get(Rank),
    Cache = OldCache#{primus_name => PName},
    ?add_room_prog(1);

%% 星河神殿第X名首次挑战成功
event(#r_evt_primus_first_fight_rank{rank = Target, cache = Cache}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_room_prog(1);
event(#r_evt_primus_first_fight_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 装备XXX符文
event(#r_evt_partner_eqpt_item{cache = OldCache = #{partner_bid := PBid, item_bid := Target}}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    #partner_base_data{name = HeroName} = partner_data:get_base(PBid),
    Cache = OldCache#{hero_name => HeroName},
    ?add_room_prog(1);
event(#r_evt_partner_eqpt_item{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 首次学习一个高级天赋
event(#r_evt_first_partnerskill_learn{cache = OldCache = #{lev := Lev, partner_bid := PBid, skill_id := SBid}}, Role, Label, QuestId, ProgressId, _Target, [{skill_lev,Lev}]) ->
    #partner_base_data{name = HeroName} = partner_data:get_base(PBid),
    #skill_data{name = SkillName} = skill_data:get_skill(SBid),
    Cache = OldCache#{hero_name => HeroName, skill_name => SkillName},
    ?add_room_prog(1);
event(#r_evt_first_partnerskill_learn{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 加入公会
event(#r_evt_join_guild{cache = Cache}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?set_room_prog(1);

%% 创建公会
event(#r_evt_build_guild{cache = Cache}, Role, Label, QuestId, ProgressId, _Target, _Param) ->
    ?set_room_prog(1);

%% 圣器等级
event(#r_evt_hallows_rank{cache = Cache = #{lev := Lev}}, Role, Label, QuestId, ProgressId, _Target, [{lev, Lev}]) ->
    ?set_room_prog(1);
event(#r_evt_hallows_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 指定卡库出指定英雄
event(#r_evt_first_recruit{cache = OldCache = #{partner_infos := PartnerInfo, group_id := Target}}, Role, Label, QuestId, ProgressId, Target, [{bind_star,NeedStar}]) ->
    case [PBidT || {PBidT, Star} <- PartnerInfo, Star >= NeedStar] of
        L = [PBid | _] ->
            #partner_base_data{name = HeroName} = partner_data:get_base(PBid),
            Cache = OldCache#{hero_name => HeroName},
            ?add_room_prog(length(L));
        _ -> ok
    end;
event(#r_evt_first_recruit{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 通关星命塔指定层数
event(#r_evt_star_tower_floor{cache = OldCache}, Role = #role{m_star_tower = #m_star_tower{max_tower = MaxTower}}, Label, QuestId, ProgressId, _Target, []) ->
    Cache = OldCache#{tower_dun_number => integer_to_binary(MaxTower)},
    ?set_room_prog(MaxTower);

%% 通关远征模式
event(#r_evt_expedition_pass{cache = Cache = #{difficulty := Difficulty, floor := Floor}}, Role, Label, QuestId, ProgressId, _Target, [{expedition_difficulty, Difficulty, Floor}]) ->
    ?set_room_prog(1);
event(#r_evt_expedition_pass{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 添加第X个好友
event(#r_evt_friend_add{cache = Cache}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_room_prog(1);
event(#r_evt_friend_add{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 添加第X个好友
event(#r_evt_friend_cluster_add{cache = Cache}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_room_prog(1);
event(#r_evt_friend_cluster_add{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 首次获得跨服竞技场结算
event(#r_evt_arena_cluster_rankget{cache = Cache}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?add_room_prog(1);
event(#r_evt_arena_cluster_rankget{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 跨服竞技场结算首次进入前X名
event(#r_evt_arena_cluster_rank{cache = Cache = #{arena_cluster_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_arena_cluster_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 冠军赛首次获得前X强
event(#r_evt_championships_end_rank{cache = Cache = #{arena_champion_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_championships_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 跨服天梯结算首次进入前X名
event(#r_evt_sky_ladder_end_rank{cache = Cache = #{sky_ladder_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_sky_ladder_end_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 首次获得段位赛段位结算
event(#r_evt_arena_elite_end_levget{cache = OldCache = #{arena_elite_lev := ELev}}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ELevName = arena_elite_data:get_lev_name(ELev),
    Cache = OldCache#{arena_elite_lev_name => ELevName},
    ?add_room_prog(1);
event(#r_evt_arena_elite_end_levget{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 段位赛首次达到X段位
event(#r_evt_arena_elite_end_lev{cache = Cache = #{arena_elite_lev := ELev}}, Role, Label, QuestId, ProgressId, _Target, [{lev,NeedLev}]) when ELev>=NeedLev ->
    ?add_room_prog(1);
event(#r_evt_arena_elite_end_lev{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 段位赛每次赛季结算达到前X名
event(#r_evt_arena_elite_end_rankget{cache = Cache = #{arena_elite_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_arena_elite_end_rankget{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 第一次达到竞技场前X名
event(#r_evt_arena_firstrank_end{cache = Cache = #{arena_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_arena_firstrank_end{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 竞技场累计被膜拜X次
event(#r_evt_arena_like_number{cache = Cache = #{arena_like_number := Num}}, Role, Label, QuestId, ProgressId, Target, _Param) ->
    ?set_room_prog(Num);
event(#r_evt_arena_like_number{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 公会副本首次伤害排名为前X名
event(#r_evt_guild_dun_rank{cache = Cache = #{guild_dun_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_guild_dun_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 公会战首次战绩达到前X名
event(#r_evt_guild_war_rank{cache = Cache = #{guild_war_rank := Rank}}, Role, Label, QuestId, ProgressId, Target, _Param) when Rank>0 andalso Rank =< Target ->
    ?add_room_prog(1);
event(#r_evt_guild_war_rank{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

%% 首次给英雄装备神装极品4件套（同一星级）
event(#r_evt_partner_holy_eqpt{cache = Cache = #{holy_eqpt_jie := Jie}}, Role, Label, QuestId, ProgressId, Target, _Param) when Jie >= Target ->
    ?add_room_prog(1);
event(#r_evt_partner_holy_eqpt{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param) ->
    ok;

event(#r_evt_role_register_days{cache = OldCache}, Role = #role{reg_time = RegTime, max_power = MaxPower}, Label, QuestId, ProgressId, Target, _Param) ->
    RegDay = date:day_diff(date:unixtime(), RegTime) + 1,
    case RegDay >= Target of
        true ->
            Str = var:get_var(Role, other, ?var_other_best_power_formations, ?T("虚位以待")),
            Cache = OldCache#{max_power => integer_to_binary(MaxPower), max_power_partne_rteam => Str, time => RegTime + ?day_s(Target - 1)},
            ?set_room_prog(1);
        _ ->
            ok
    end;

event(Evt, Role, Label, QuestId, _ProgressId, Target, Param) ->
    ?ERR("[Name:~ts][Label:~w][Id:~w]收到无法处理的进度事件[Evt:~w][Target:~w][Param:~w]", [Role#role.name, Label, QuestId, Evt, Target, Param]),
    remove. %% 该触发器已经不能正常工作，删除掉吧

%%--------------------------------------------------------------------
%% @doc
%% 任务进度监控事件
%% @end
%%--------------------------------------------------------------------

%% 删除物品
monitor_event(#evt_del_item{base_id = Target, num = DelNum}, Role = #role{p_bag = Bag}, Label, QuestId, ProgressId, Target, _Param, TriRef) ->
    {_, BagNum} = package:count(by_base_id, Target, Bag),
    %% {_, StoreNum} = package:count(by_base_id, Target, Store),
    %% ?set_mon_prog(BagNum + StoreNum + 1 - DelNum);
    NewNum = erlang:max(BagNum + 1 - DelNum, 0),
    ?set_mon_prog(NewNum);
monitor_event(#evt_del_item{}, _Role, _Label, _QuestId, _ProgressId, _Target, _Param, _TriRef) ->
    ok;

monitor_event(Evt, Role, Label, QuestId, _ProgressId, Target, Param, TriRef) ->
    NewRole = role_trigger:del(TriRef, Role),
    ?ERR("任务[~w ~w]收到无法处理的进度监听事件 [Evt]: ~w [Target]:~w [Param]: ~w", [Label, QuestId, Evt, Target, Param]),
    {remove, NewRole}. %% 该触发器已经不能正常工作，删除掉吧

%% 移除监控事件
remove_monitor(#evt_commit_quest{id = QId}, Role, QId, TriRefs) ->
    NewRole = role_trigger:del(TriRefs, Role),
    {remove, NewRole};
remove_monitor(_Evt, _Role, _QId, _TriRef) ->
    ok.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%%--------------------------------------------------------------------
%% @doc
%% 监控任务进度的完成情况
%% @end
%%--------------------------------------------------------------------
monitor_quest_prog(QuestType, P = #quest_progress{label = EvtLabel, param = Param}, #quest{id = QId}, Role = #role{}) ->
    case lists:keyfind(monitor, 1, Param) of
        Data when is_tuple(Data) ->
            do_monitor_quest_prog(QuestType, EvtLabel, P, QId, Role);
        false ->
            Role
    end;
monitor_quest_prog(QuestType, P = #quest_progress{label = EvtLabel, param = Param}, QId, Role = #role{}) ->
    case lists:keyfind(monitor, 1, Param) of
        Data when is_tuple(Data) ->
            do_monitor_quest_prog(QuestType, EvtLabel, P, QId, Role);
        false ->
            Role
    end.

do_monitor_quest_prog(TypeLabel, evt_get_item, #quest_progress{id = ProgId, target = Target, param = Param}, QId, Role = #role{trigger = {NextId, _Triggers}}) ->
    TriRef1 = {evt_commit_quest, NextId},
    TriRef2 = {evt_del_item, NextId + 1},
    {TriRef1, Role1} = role_trigger:add(#trigger{label = evt_commit_quest, m = ?MODULE, f = remove_monitor, a = [QId, TriRef2]}, Role),

    {TriRef2, Role2} = role_trigger:add(#trigger{label = evt_del_item, m = ?MODULE, f = monitor_event, a = [TypeLabel, QId, ProgId, Target, Param, TriRef1]}, Role1),

    Role2;
do_monitor_quest_prog(_QuestType, _EvtLabel, _P, _Q, Role) ->
    ?ERR("未知任务进度监控事件[~w][~w]", [{_QuestType, _EvtLabel}, _Q]),
    Role.
