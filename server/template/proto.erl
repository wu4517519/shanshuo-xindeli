%%----------------------------------------------------
%% {{desc}}
%%
%% @author {{author}}
%%----------------------------------------------------
-module(proto_{{mod}}).
-export([info/0, cfg/0]).
-include("protocol.hrl").

info() -> {
        "{{desc}}"
        ,[]
    }.

-spec cfg() -> [#rpc{}].
cfg() ->
    [
    ].
