%%----------------------------------------------------
%% 家园接口
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(home_lib).
-export([
    gm_reset/1
    ,lookup/1
    ,lookup_ext/1
    ,lookup_with_name/1
    ,get_soft/1
    ,cluster_lookup/1
    ,get_visit/1
    ,cluster_get_visit/1
]).
-include("common.hrl").
-include("role.hrl").
-include("home.hrl").

%% 家园重置
gm_reset(Role = #role{id = RoleId}) ->
    NRole = Role#role{m_home = home:init()},
    d_ets_lib:clear_d_ets(home_mgr:tab(RoleId), RoleId),
    {ok, NRole}.

%% @doc 查看家园信息
-spec lookup(role_id()) -> false | {ok, #home{}}.
lookup(RoleId) ->
    Tab = home_mgr:tab(RoleId),
    case ets:lookup(Tab, RoleId) of 
        [Home] ->
            {ok, Home};
        [] ->
            case dets:lookup(Tab, RoleId) of 
                [Home] ->
                    %% todo 版本转换处理
                    {ok, NewHome} = home_ver:do_home(Home),
                    home_mgr:update_ets(NewHome, ets),
                    {ok, NewHome};
                [] ->
                    false
            end 
    end.

%% @doc 查看家园额外信息
-spec lookup_ext(role_id()) -> false | {ok, #home_ext{}}.
lookup_ext(RoleId) ->
    case ets:lookup(home_ext, RoleId) of
        [HomeExt] ->
            {ok, HomeExt};
        [] ->
            case dets:lookup(home_ext, RoleId) of
                [HomeExt] ->
                    home_mgr:update_ets(HomeExt, ets),
                    {ok, HomeExt};
                [] -> %% 此处没有，则直接初始化
                    HomeExt = #home_ext{id = RoleId},
                    home_mgr:update_ets(HomeExt, ets),
                    {ok, HomeExt}
            end
    end.

%% @doc 顺便获取角色名字
-spec lookup_with_name(role_id()) -> false | {ok, #home{}}.
lookup_with_name(RoleId) ->
    case lookup(RoleId) of
        {ok, Home0 = #home{bid = RName0}} ->
            case RName0 == 0 of
                true -> %% 老数据，还没有更改为名字字段
                    case ets:lookup(home_rand_visit_bak, RoleId) of
                        [#home_rand_visit{name = RName}] ->   %% 讲道理所有开家园的玩家应该都能从这里取出其名字
                            Home = Home0#home{bid = RName},
                            {ok, Home};
                        _ ->
                            Home = Home0#home{bid = <<"房主"/utf8>>},
                            {ok, Home}
                    end;
                _ ->
                    {ok, Home0}
            end;
        _ ->
            false
    end.

%% 获取玩家舒适度
-spec get_soft(role_id()) -> pos_integer().
get_soft(RoleId) ->
    case lookup(RoleId) of
        {ok, #home{soft = Soft}} -> Soft;
        _ -> 0
    end.

%% @doc 跨服查看家园信息
-spec cluster_lookup(role_id()) -> {false, bitstring()} | {ok, #home{}}.
cluster_lookup(TarRoleId) ->
    case cluster_lib:call(element(2, TarRoleId), ?MODULE, lookup_with_name, [TarRoleId]) of
        {ok, Home} ->
            {ok, Home};
        false ->
            {false, ?T("对方尚未开启家园玩法")};
        _ ->
            {false, ?T("暂时无法访问家园")}
    end.

%% 获取访客信息
-spec get_visit(role_id()) -> list().
get_visit(RoleId) ->
    case home_lib:lookup_ext(RoleId) of
        {ok, #home_ext{visitors = Visitors}} -> Visitors;
        _ -> []
    end.

%% 跨服获取访客信息
-spec cluster_get_visit(role_id()) -> list().
cluster_get_visit(TarRoleId) ->
    case cluster_lib:call(element(2, TarRoleId), ?MODULE, get_visit, [TarRoleId]) of
        List when is_list(List)-> List;
        _ -> []
    end.
