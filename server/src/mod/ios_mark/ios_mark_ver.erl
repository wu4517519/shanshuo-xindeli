%%----------------------------------------------------
%% ios评分版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(ios_mark_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("ios_mark.hrl").

do(Data = #m_ios_mark{ver = ?ios_mark_ver}) ->
    {ok, Data};
do(Data) ->
    ?ERR("ios评分版本转换未知旧数据"),
    {ok, Data}.
