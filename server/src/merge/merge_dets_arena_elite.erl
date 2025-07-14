%%----------------------------------------------------
%% 精英赛合服处理模块
%% @author lfl 240039421@qq.com
%%----------------------------------------------------
-module(merge_dets_arena_elite).
-export([
        do_init/1
        ,do_convert/2
        ,do_end/1
    ]).
-include("common.hrl").
-include("merge.hrl").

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
    dets:open_file(arena_elite_other, [{file, "../dets/arena_elite_other.dets"}, {type, set}, {keypos, 1}]),
    dets:delete_all_objects(arena_elite_other),
    ets:new(arena_elite_other, [named_table, public, set, {keypos, 1}]),
    merge_other(L),
    dets:close(arena_elite_other),
    ok.

merge_other([]) ->
    %% 处理完毕
    ok;
merge_other([PlatformZone | T]) ->
    {ok, DetsFlag} = util:string_to_term("arena_elite_other_" ++ PlatformZone),
    dets:open_file(DetsFlag, [{file, "../dets/" ++ PlatformZone ++ "/arena_elite_other.dets"}, {type, set}]),
    case dets:first(DetsFlag) of
        '$end_of_table' ->
            ?INFO("~s 目录下没有需要合并的环境变量数据", [PlatformZone]);
        _ ->
            dets:traverse(DetsFlag,
                fun(Data) ->
                    handle_compare(Data, PlatformZone),
                    continue
                end
            ),
            ok
    end,
    dets:close(DetsFlag),
    merge_other(T).

%% 处理比较
handle_compare(Data = {Key = arena_elite_max_zone_info, List1}, _PlatformZone) ->
    case ets:lookup(arena_elite_other, Key) of
        [{Key, List2}] ->
            List = util:if_true(length(List1) > length(List2), List1, List2),
            ets:insert(arena_elite_other, {Key, List}),
            dets:insert(arena_elite_other, {Key, List});
        [] ->
            ets:insert(arena_elite_other, Data),
            dets:insert(arena_elite_other, Data)
    end;
handle_compare(Data = {Key = hallows_award, AddRanks, Time1}, _PlatformZone) ->
    case ets:lookup(arena_elite_other, Key) of
        [{Key, Ranks, Time2}] ->
            ets:insert(arena_elite_other, {Key, AddRanks ++ Ranks, max(Time2, Time1)}),
            dets:insert(arena_elite_other, {Key, AddRanks ++ Ranks, max(Time2, Time1)});
        [] ->
            ets:insert(arena_elite_other, Data),
            dets:insert(arena_elite_other, Data)
    end;
handle_compare(_, _) ->
    ok.
