%%----------------------------------------------------
%% @doc 取第一个服的表所有数据
%%
%% @author wedding
%% @end
%%----------------------------------------------------
-module(merge_dao_mergefirst).

-export([
        do_init/1
        ,do_convert/2
        ,do_end/1
    ]
).

-include("common.hrl").
-include("merge.hrl").

do_init(Table = #merge_table{server = #merge_server{index = 1}, columns = Columns}) ->
    merge_util:batch_insert_offset(Table, Columns);
do_init(Table) ->
    {ok, [], Table}.

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.
