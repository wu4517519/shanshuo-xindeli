%%----------------------------------------------------
% 跨服分组处理
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cluster_data).
-export([
     get_group/2
]).

get_group(SysFlag, {_, SrvId}) ->
    do_get_group(sys_group(SysFlag), SrvId);
get_group(SysFlag, P) ->
    do_get_group(sys_group(SysFlag), P).

{{sys_group}}
sys_group(_) -> 0.

{{do_get_group}}
do_get_group(_, _) -> 0.
