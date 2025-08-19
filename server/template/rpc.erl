%%----------------------------------------------------
%%  {{desc}}
%%
%% @author {{author}}
%%----------------------------------------------------
-module({{mod}}).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
