%%----------------------------------------------------
%% 背包数据转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(package_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("package.hrl").

do(Role = #role{p_eqm = PEqm, p_bag = PBag}) ->
    {ok, NPEqm} = do(PEqm),
    {ok, NPBag} = do(PBag),
    {ok, Role#role{p_eqm = NPEqm, p_bag = NPBag}};

do(Package = #package{items = Items}) ->
    NewItem = [item_ver:do(I, #{})|| I <- Items],
    {ok, Package#package{items = NewItem}};
do(Package) ->
    ?ERR("未知的旧数据:~w", [Package]),
    {ok, Package}.
