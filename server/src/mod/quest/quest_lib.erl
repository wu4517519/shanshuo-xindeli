%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 任务通用模块
%%% @end
%%% Created : 27 Apr 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(quest_lib).

%% API
-export([
         get_type_quest/2
         , push_stats/2
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-ifdef(enable_gm_cmd).
-export([gm_lookup_quest/2, finish_line/2]).
-spec gm_lookup_quest(integer(), #role{}) -> binary().
gm_lookup_quest(0, #role{m_quest = #m_quest{quest = Quests}}) ->
    Ids = [Id || #quest{id = Id} <- Quests],
    util:fbin("已接任务列表:~w", [lists:reverse(Ids)]);
gm_lookup_quest(1, #role{m_quest = #m_quest{acceptable = Acceptable}}) ->
    util:fbin("可接任务列表:~w", [Acceptable]);
gm_lookup_quest(2, #role{m_quest = #m_quest{finished = Finished}}) ->
    util:fbin("已完成任务列表:~w", [Finished]);
gm_lookup_quest(QuestId, #role{m_quest = #m_quest{quest = Quests}}) when is_integer(QuestId) ->
    case lists:keyfind(QuestId, #quest.id, Quests) of
        Quest = #quest{name = Name, finish = Finish, progress = Progress} ->
            IsFinished = case Finish of ?true -> "已完成"; _ -> "未完成" end,
            ProgStatus = [util:flist("{进度Id：~w, 是否完成：~w}", [ProgId, ProgFinish]) ||
                             #quest_progress{id = ProgId, finish = ProgFinish} <- Progress
                         ],
            util:fbin("id：~w, 名称：~ts, 完成状态：~ts， 进度状态：~ts~n服务端数据：~w",
                       [QuestId, Name, IsFinished, string:join(ProgStatus, ","), Quest]
                      );
        _ ->
            util:fbin("未知的已接任务Id:~w", [QuestId])
    end;
gm_lookup_quest(_, _) ->
    "未知任务类型".

%% @doc GM命令完成任务链
-spec finish_line(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
finish_line(Role = #role{m_quest = Mquest = #m_quest{quest = Quests, finished = FinL}}, Id) ->
    case quest_data:get(Id) of
        #quest_data{pre_quest = PreQ} ->
            case lists:member(Id, FinL) of
                true -> {ok, Role};
                _ ->
                    NewQuests = [#quest{id = Id} | lists:keydelete(Id, #quest.id, Quests)],
                    case quest:force_commit(Id, Role#role{m_quest = Mquest#m_quest{quest = NewQuests}}) of
                        {ok, NRole} when is_list(PreQ) andalso PreQ =/= [] ->
                            [PreId | _] = PreQ,
                            finish_line(NRole, PreId);
                        _ ->
                            {ok, Role}
                    end
            end;
        _ ->
            {ok, Role}
    end.
-endif.

%%%===================================================================
%%% API
%%%===================================================================

%% 推送任务键值对格式的统计数据
-spec push_stats(integer(), #role{}) -> ok.
push_stats(Type, Role) ->
    push_stats([Type], Role, []).

push_stats([], _Role, []) ->
    ok;
push_stats([], _Role, _Acc) ->
    %% role:pack_send(Role, 10411, {Acc}),
    ok;
push_stats([Type | Rest], Role, Acc) ->
    case get_kv_stats(Type, Role) of
        {true, QuestStats} ->
            push_stats(Rest, Role, [QuestStats | Acc]);
        {other, QuestStats} ->
            push_stats(Rest, Role, [QuestStats | Acc]);
        false ->
            push_stats(Rest, Role, Acc)
    end.

%% 获取任务键值对格式的属性
get_kv_stats(
    Type
    , _Role = #role{m_quest = #m_quest{}}
) ->
    {Flag, Stats, Array} = {false, [], []},
    case Flag of
        true -> {true, #quest_stats{type = Type, stats = Stats, desc = Array}};
        other -> {other, #quest_stats{type = Type, stats = Stats, desc = Array}};
        _ -> false
    end.

%% @doc 获取同一类型任务
-spec get_type_quest([#quest{}], integer()) -> [#quest{}].
get_type_quest(List, Type) ->
    get_type_quest(List, Type, []).
get_type_quest([], _Type, Acc) -> Acc;
get_type_quest([Q = #quest{type = Type} | T], Type, Acc) ->
    get_type_quest(T, Type, [Q | Acc]);
get_type_quest([Q | T], Type, Acc) when is_integer(Q) ->
    NewAcc = case quest_data:get(Q) of
                 #quest_data{type = Type} -> [Q | Acc];
                 _ -> Acc
             end,
    get_type_quest(T, Type, NewAcc);
get_type_quest([_Q | T], Type, Acc) ->
    get_type_quest(T, Type, Acc).

%%%===================================================================
%%% Internal functions
%%%===================================================================
