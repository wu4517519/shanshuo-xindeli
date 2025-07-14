%%----------------------------------------------------
%% ios评分
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(ios_mark).
-export([
%%    login/1
%%    ,update_quest/3
%%    ,push_quest/1
%%    ,init/0
]).
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("ios_mark.hrl").

%%%%初始化
%%init() ->
%%    #m_ios_mark{}.
%%
%%%% @doc 登录修正 加载任务
%%-spec login(#role{}) -> {ok, #role{}}.
%%login(Role = #role{channel = <<"syios_", _/binary>>, m_ios_mark = #m_ios_mark{quest_list = QuestList}}) ->
%%    %%修复旧数据
%%    OldQuestList = quest_revise:do_list(Role, ios_mark, QuestList),
%%    ALLDataQuestList = ios_mark_data:get_quest_list(),
%%    %%添加新任务
%%    NewQuestList = add_new_quest(ALLDataQuestList, OldQuestList, Role),
%%    %% 给所有未完成的任务加触发器
%%    {NewQuestsList1, NewRole = #role{m_ios_mark = IosMark}} = quest:load_quest(NewQuestList, [], ios_mark, Role),
%%    NewIosMark = IosMark#m_ios_mark{quest_list = NewQuestsList1},
%%    NewRole1 = NewRole#role{m_ios_mark = NewIosMark},
%%    {ok, NewRole1};
%%login(Role) ->
%%    {ok, Role}.
%%
%%%% @doc 任务进度更新
%%-spec update_quest(#role{}, #quest{}, #quest_progress{}) -> #role{}.
%%update_quest(Role = #role{m_ios_mark = IosMark = #m_ios_mark{quest_list = QuestList}}, Q = #quest{id = QuestId, progress = P}, Progress = #quest_progress{id = ProgressId}) ->
%%    NewP = lists:keyreplace(ProgressId, #quest_progress.id, P, Progress),
%%    case [false || #quest_progress{finish = ?false} <- NewP] of
%%        [] -> %% 所有进度完成 本成就可提交
%%            NewQuest = Q#quest{progress = NewP, finish = ?true},
%%            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
%%            NewRole = Role#role{m_ios_mark = IosMark#m_ios_mark{quest_list = NewQuestList}},
%%            push_quest([NewQuest]),
%%            NewRole;
%%        _ -> %% 有进度没完成 还不能提交
%%            NewQuest = Q#quest{progress = NewP},
%%            NewQuestList = lists:keyreplace(QuestId, #quest.id, QuestList, NewQuest),
%%            Role#role{m_ios_mark = IosMark#m_ios_mark{quest_list = NewQuestList}}
%%    end.
%%
%%%% @doc 推送任务信息
%%-spec push_quest(list()) -> ok.
%%push_quest(List) ->
%%    CliList = [to_cli(I) || I <- List],
%%    sys_conn:pack_send(10986, {CliList}),
%%    ok.
%%
%%%%%===================================================================
%%%%% Internal functions
%%%%%===================================================================
%%%%添加新任务
%%add_new_quest([], QuestList, _Role) ->
%%    QuestList;
%%add_new_quest([#ios_mark_data{id = Id, progress = Progress, quest_type = QuestType} | Rest], QuestList, Role) ->
%%    case lists:keymember(Id, #quest.id, QuestList) of
%%        true ->
%%            add_new_quest(Rest, QuestList, Role);
%%        _ ->
%%            Progress1 = quest_prog_init:do(Role, Progress, Id),
%%            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
%%                         [] -> ?true;
%%                         _ -> ?false
%%                     end,
%%            Quest = #quest{id = Id, finish = Finish, progress = Progress1, type = QuestType},
%%            add_new_quest(Rest, [Quest | QuestList], Role)
%%    end.
%%
%%%%转换成客户端格式
%%to_cli(#quest{id = Id, finish = Finish, type = Type, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
%%    {Id, Type, Finish, TarVal, Val};
%%to_cli(#quest{id = Id, type = Type, finish = Finish, progress = []}) ->
%%    {Id, Type, Finish, 1, 1}.