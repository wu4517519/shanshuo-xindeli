%%----------------------------------------------------
%% 任务AI
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(tester_ai_quest).
-export([init/1, act_list/1, handle/2, do_ai/2]).
-include("common.hrl").
-include("role.hrl").
-include("tester.hrl").
-include("item.hrl").
init(Tester = #tester{mod = questgm}) ->
    tester:pack_send(10399, {<<"任务重置">>}),
    tester:pack_send(12400, {}),
    tester:pack_send(12401, {}),
    Fun = fun(81071) -> ok;
        (Id) ->
            put(ai, [{gm_accept_quest, Id}, util:rand_list([{rand_map}, {rand_point}, {rand_map_npc}, {rand_obj, npc}, {none}, {none}]), {gm_commit_quest, Id} | get(ai)])
    end,
    [Fun(Id) || Id <- lists:reverse(quest_data:list())],
    Tester#tester{next_add = 6000}.

act_list(questgm) -> [check_lev, rand_proto, wayfind, in_combat, rand_combat, ai];
act_list(_) -> [].

handle(check_lev, Tester = #tester{lev = Lev}) ->
    Rand = util:rand(1, 2000),
    case Rand of
        1 -> tester:pack_send(10399, {util:fbin("加经验 ~w", [util:rand(100, Lev * 200)])});
        _ -> skip
    end,
    case get(ai) of
        [] -> {restart, Tester};
        _ when Lev >= 30 andalso Rand < 200 -> {restart, Tester};
        _ when Rand =:= 1 andalso Lev >= 25 -> {restart, Tester};
        _ -> {ok, Tester}
    end;
handle(Label, Tester) ->
    tester_ai_base:handle(Label, Tester).

do_ai({gm_accept_quest, Id}, Tester) ->
    %% ?INFO("接取任务=======~w", [Id]),
    tester:pack_send(10399, {util:fbin("接取任务 ~w", [Id])}),
    {ok, Tester};
do_ai({gm_commit_quest, Id}, Tester) ->
    %% ?INFO("完成任务==========~w", [Id]),
    tester:pack_send(10399, {util:fbin("完成任务 ~w", [Id])}),
    {ok, Tester};
do_ai(Ai, Tester) ->
    tester_ai_base:do_ai(Ai, Tester).
