%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%% 排行榜 合服
%%% @end
%%% Created : 14. 十一月 2017 10:33
%%%-------------------------------------------------------------------
-module(merge_dets_rank).

%% API
-export([
    do_init/1
    ,do_convert/2
    ,do_end/1
]).
-include("common.hrl").
-include("merge.hrl").
-include("rank.hrl").

do_init(Table = #merge_table{server = #merge_server{index = Size, size = Size}}) ->
    SrvList = merge_util:all_server(),
    List = [util:to_list(util:fbin(<<"~s_~w">>, [Platform, ZoneId])) || #merge_server{platform = Platform, zone_id = ZoneId} <- SrvList],
    merge(List),
    {ok, [], Table};
do_init(Table) -> {ok, [], Table}.

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.

%% ----------------------------------
%% 内部函数
%% ----------------------------------
merge(L) ->
    dets:open_file(sys_rank, [{file, "../dets/sys_rank.dets"}, {type, set}, {keypos, #rank.type}]),
    dets:delete_all_objects(sys_rank),
    ets:new(sys_rank, [named_table, public, set, {keypos, #rank.type}]),
    fetch_data(L),
    [resort_rank(RankType) || RankType <- rank_types()],
    dets:from_ets(sys_rank, sys_rank),
    dets:close(sys_rank),
    ok.

fetch_data([]) ->
    %% 处理完毕
    ok;
fetch_data([PlatformZone | T]) ->
    {ok, DetsFlag} = util:string_to_term("sys_rank" ++ PlatformZone),
    dets:open_file(DetsFlag, [{file, "../dets/" ++ PlatformZone ++ "/sys_rank.dets"}, {type, set}, {keypos, #rank.type}]),
    [fetch_data_to_ets(DetsFlag, RankType) || RankType <- rank_types()],
    dets:close(DetsFlag),
    fetch_data(T).

fetch_data_to_ets(DetsFlag, RankType) ->
    case dets:lookup(DetsFlag, RankType) of
        [] -> ok;
        [R = #rank{list = List}] ->
            case ets:lookup(sys_rank, RankType) of
                [] -> ets:insert(sys_rank, R);
                [#rank{list = List1}] ->
                    ets:insert(sys_rank, R#rank{list = List1 ++ List})
            end
    end.

resort_rank(RankType) ->
    case ets:lookup(sys_rank, RankType) of
        [] -> ok;
        [#rank{list = []}] -> ok;
        [R = #rank{list = List}] ->
            #rank_cfg{keys = Keys} = rank_zone:cfg(RankType),
            Sort = fun(A, B) ->
                    gen_sort_element(Keys, A) >= gen_sort_element(Keys, B)
            end,
            ListSorted = lists:sort(Sort, List),
            {L1, _L2} = list_util:split(100, ListSorted),
            LastVal = element(lists:last(Keys), lists:last(L1)),
            NewR = R#rank{list = L1, len = length(L1), last_val = LastVal, ctime = date:unixtime()},
            ets:insert(sys_rank, NewR)
    end.

gen_sort_element(Keys, Element) ->
    F = fun({asc, Pos}) -> -element(Pos, Element);
        (Pos) -> element(Pos, Element)
    end,
    list_to_tuple(lists:map(F, lists:reverse(Keys))).

%% @doc 需要合并的排行榜
rank_types() -> [?rank_dungeon, ?rank_star_tower,?rank_role_power, ?rank_element_temple, ?rank_dungeon_heaven].
