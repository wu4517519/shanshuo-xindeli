%%----------------------------------------------------
%% 常规合并处理 取首服数据
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(merge_dets_first).
-export([
         do_init/1
        ,do_convert/2
        ,do_end/1
    ]).

-include("common.hrl").
-include("merge.hrl").

do_init(Table = #merge_table{server = #merge_server{index = Size, size = Size}, columns = Args}) ->
    apply(merge_util, dets_merge_first, Args),
    {ok, [], Table};
do_init(Table) -> {ok, [], Table}.

%% 处理数据
do_convert([], Table) -> {ok, Table}.

%% 最后执行一下,释放资源
do_end(_Table) -> ignore.
