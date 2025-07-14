%%----------------------------------------------------
%% 联盟数据 合并处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(merge_dets_guild).
-export([
         do_init/1
        ,do_convert/2
        ,do_end/1
    ]).

-include("common.hrl").
-include("merge.hrl").
-include("guild.hrl").

do_init(Table = #merge_table{server = #merge_server{index = Size, size = Size}}) ->
    merge_util:dets_merge(guild, "guild.dets", set, #guild.id, fun ver_convert/1),
    {ok, [], Table};
do_init(Table) -> {ok, [], Table}.

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.

%% 数据版本转换处理
ver_convert(G = #guild{name = Gname}) ->
    case ets:match_object(guild, #guild{name = Gname, _ = '_'}) of
        [G1 = #guild{}] -> 
            case compare(G, G1) of 
                true ->
                    NewG1 = rename(G1),
                    ets:insert(guild, NewG1),
                    dets:insert(guild, NewG1),
                    {ok, G};
                false ->
                    {ok, rename(G)} 
            end;
        [] ->
            {ok, G} 
    end;
ver_convert(Data) ->
    {ok, G} = guild_mgr:ver(Data),
    ver_convert(G).

%% 联盟改名处理
rename(G = #guild{id = {_Gid, GSrvId}, name = Gname}) ->
    [SrvSn | _T] = lists:reverse(re:split(bitstring_to_list(GSrvId), "_", [{return, list}])),
    NewGname = util:fbin(<<"【S~s】~ts"/utf8>>, [SrvSn, Gname]),
    ?INFO("联盟同名处理:~ts==>~ts", [Gname, NewGname]),
    NewG = G#guild{name = NewGname},
    case ets:match_object(guild, #guild{name = NewGname, _ = '_'}) of
        [] -> NewG;
        [_] -> rename_n(NewG, 1)
    end.
rename_n(G = #guild{name = Gname}, N) ->
    NewGname = util:fbin(<<"~ts~w">>, [Gname, N]),
    case ets:match_object(guild, #guild{name = NewGname, _ = '_'}) of
        [] -> G#guild{name = NewGname};
        [_] -> rename_n(G, N + 1)
    end.

%% 联盟比较
compare(#guild{lev = Lev1, members_num = Num1, power = Power1, create_time = Time1}, #guild{lev = Lev2, members_num = Num2, power = Power2, create_time = Time2}) ->
    {Lev1, Num1, Power1, -Time1} > {Lev2, Num2, Power2, -Time2}.
