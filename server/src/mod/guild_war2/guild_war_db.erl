%%----------------------------------------------------
%% 公会战
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_db).
-export([
    is_match/1
    ,get_role/1
    ,get_sign/1
    ,get_match_info/1
    ,update_ets/2
    ,update_ets/3
    ,sync_data/4
    ,load/1
    ,get_role_defs/2
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("guild_war.hrl").
-include("cluster.hrl").

%% @doc 是否公会战期间
-spec is_match(guild_id()) -> true | false.
is_match(Gid) ->
    ets:member(guild_war_match, Gid).

%% @doc 获取角色信息
-spec get_role(role_id()) -> {ok, #guild_war_role{}} | false.
get_role(Role = #role{id = RoleId, name = Name, lev = Lev, face_id = Face}) ->
    case get_role(RoleId) of 
        {ok, R} -> {ok, R#guild_war_role{name = Name, lev = Lev, face = Face}};
        _ -> role_convert:do(guild_war_role, Role)
    end;
get_role(RoleId) ->
    case ets:lookup(guild_war_role, RoleId) of 
        [R] -> {ok, R};
        _ -> false 
    end.

%% @doc 获取报名信息
-spec get_sign(guild_id()) -> {ok, #guild_war_sign{}} | undefined.
get_sign(Gid) ->
    case catch ets:lookup(guild_war_sign, Gid) of
        [GWar] -> {ok, GWar};
        _ -> undefined
    end.

%% @doc 获取本服联盟战信息
-spec get_role_defs(guild_id(), pos_integer()) -> list().
get_role_defs(Gid, Pos) ->
    case get_sign(Gid) of
        {ok, G = #guild_war_sign{gid = Gid, defense = Defs}} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Defs) of
                #guild_war_role{id = Id, defense = []} ->
                    case guild_war:to_guild_war_role(Id) of
                        #guild_war_role{defense = Defens} ->
                            guild_war_mgr:info({update_guild_war_role_defs, Gid, Pos, Defens}),
                            Defens;
                        _ ->
                            []
                    end;
                #guild_war_role{defense = Defens} ->
                    Defens;
                _ -> []
            end;
        _ -> []
    end.

%% @doc 获取上次选择成员信息
-spec get_match_info(role_id()) -> list().
get_match_info(Gid) ->
    L = guild_war_mgr:get_match_info(),
    L2 = [{Gid1, Gid2} || {Gid1, _, _GName1, _Rank1, Gid2, _, _GName2, _Rank2, _, _} <- L, (Gid1 == Gid) orelse (Gid2 == Gid)],
    case lists:keyfind(Gid,1,L2) of
        {_, Gid2} -> Gid2;
        _ ->
            case lists:keyfind(Gid,2,L2) of
                {Gid2, _} -> Gid2;
                _ -> undefined
            end
    end.

%% @doc 更新ets/dets信息
-spec update_ets(atom(), tuple()) -> ok.
update_ets(Tab, Data) ->
    update_ets(Tab, Data, all).
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, reset_ets) ->
    ets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets);
update_ets(Tab, _Data, clear) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab);
update_ets(Tab, Data, del) ->
    ets:delete(Tab, Data),
    dets:delete(Tab, Data);
update_ets(Tab, Data, del_object) ->
    ets:delete_object(Tab, Data),
    dets:delete_object(Tab, Data);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

%% @doc 同步数据处理
-spec sync_data(Tab::atom(), Key::pos_integer(), function(), list() | tuple()) -> ok.
sync_data(_Tab, _Key, _Fun, []) -> ok;
sync_data(Tab, Key, Fun, [I | T]) ->
    sync_data(Tab, Key, Fun, I),
    sync_data(Tab, Key, Fun, T);
sync_data(Tab, Key, Fun, D) ->
    case ets:lookup(Tab, element(Key, D)) of 
        [D1] -> Fun(D, D1);
        [] -> Fun(D, false)
    end.

%% @doc 数据加载
-spec load(atom()) -> ok.
load(Tab) ->
    Fun =
    fun(Data) ->
        update_ets(Tab, Data, ets),
        continue
    end,
    dets:traverse(Tab, Fun).
