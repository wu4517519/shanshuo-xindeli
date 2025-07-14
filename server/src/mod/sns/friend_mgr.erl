%%----------------------------------------------------
%  好友管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(friend_mgr).
-behaviour(gen_server).
-export([
    get_friend/2
    ,list_friends/1
    ,get_role_friend/2
    ,del_friend/2
    ,del_friends/2
    ,update_friend/1
    ,update_ets/3
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("role.hrl").
-include("friend.hrl").

%% @doc 获取指定好友的关系信息
-spec get_friend(role_id(), role_id()) -> false | #friend{}.
get_friend(Rid, Fid) ->
    lists:keyfind(Fid, #friend.fid, list_friends(Rid)).

%% @doc 获取好友列表信息
-spec list_friends(role_id()) -> [#friend{}].
list_friends(RoleId) ->
    case catch ets:lookup(friends, RoleId) of
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 获取角色好友基本信息
-spec get_role_friend(role_id(), 0|1) -> false | {ok, #role_friend{}}.
get_role_friend(RoleId, ?false) ->
    case catch ets:lookup(role_friend, RoleId) of
        [RF = #role_friend{}] -> {ok, RF};
        _ -> false
    end;
get_role_friend(RoleId, ?true) ->
    case catch ets:lookup(role_friend_cross, RoleId) of
        [RF = #role_friend{}] -> {ok, RF};
        _ -> false
    end.

%% @doc 更新好友信息
-spec update_friend(#friend{}) -> ok.
update_friend(F = #friend{myid = MyId, fid = Fid}) ->
    del_friend(MyId, Fid),
    update_ets(friends, F, all).

%% @doc 删除好友信息 单方
-spec del_friend(Rid::role_id(), Fid::role_id()) -> ok.
del_friend(Rid, Fid) ->
    ets:match_delete(friends, #friend{myid = Rid, fid = Fid, is_draw = '_', intimacy = '_', ctime = '_'}),
    dets:match_delete(friends, #friend{myid = Rid, fid = Fid, is_draw = '_', intimacy = '_', ctime = '_'}).

%% 删除双方好友关系
-spec del_friends(role_id(), role_id()) -> ok.
del_friends(Rid1, Rid2) ->
    del_friend(Rid1, Rid2),
    del_friend(Rid2, Rid1).

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    %% 好友基础信息
    {ok, role_friend} = dets:open_file(role_friend, [{file, "./dets/role_friend.dets"}, {keypos, #role_friend.id}]),
    ets:new(role_friend, [set, named_table, public, {keypos, #role_friend.id}]),
    %% 跨服好友基础信息
    dets:open_file(role_friend_cross, [{file, "./dets/role_friend_cross.dets"}, {keypos, #role_friend.id}]),
    ets:new(role_friend_cross, [set, named_table, public, {keypos, #role_friend.id}]),
     %% 关注列表
    dets:open_file(friends, [{file, "./dets/friends.dets"}, {keypos, #friend.myid}, {type, duplicate_bag}]),
    ets:new(friends, [duplicate_bag,named_table, public, {keypos, #friend.myid}]),
     %% 黑名单列表
    dets:open_file(sns_black_list, [{file, "./dets/sns_black_list.dets"}, {keypos, 1}, {type, duplicate_bag}]),
    ets:new(sns_black_list, [duplicate_bag,named_table, public, {keypos, 1}]),

    ets:new(friend_req_list, [set, named_table, public, {keypos, 1}]),
    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%---------------------------------
%% 内部方法
%%---------------------------------

load() ->
    do_load(role_friend),
    do_load(role_friend_cross),
    do_load(friends),
    ets:from_dets(sns_black_list, sns_black_list).

do_load(Tab) ->
    put(del_object_list, []),
    Fun = fun(Data) ->
            do_load_data(Tab, ver(Tab, false, Data)),
            continue
    end,
    dets:traverse(Tab, Fun),
    [dets:delete_object(Tab, O) || O <- erase(del_object_list)],
    ok.

do_load_data(_Tab, skip) ->
    ok;
do_load_data(Tab, {ok, false, Data}) ->
    ets:insert(Tab, Data);
do_load_data(_Tab, {new_tab, Tab, Data}) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data);
do_load_data(Tab, {ok, true, Data}) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

ver(Label = role_friend, Flag,
    {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
     IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake
    }
   ) ->
    AvatarBaseId = 0,
    RF = {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
        IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake,
        AvatarBaseId
    },
    ver(Label, Flag, RF);
ver(Label = role_friend, Flag,
    {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
     IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake, AvatarBaseId
    }
   ) ->
    VipLev = 0,
    RF = {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
        IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake,
        AvatarBaseId, VipLev
    },
    ver(Label, Flag, RF);
ver(Label = role_friend, Flag,
    {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
     IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake, AvatarBaseId, VipLev
    }
   ) ->
    TeamDunId = 1,
    RF = {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
        IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsAwake,
        AvatarBaseId, VipLev,
        TeamDunId
    },
    ver(Label, Flag, RF);
ver(Label = role_friend, Flag,
        {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
            IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsHome, AvatarBaseId, VipLev,TeamDunId
        }
) ->
    Soft = case IsHome == ?true of
               true -> home_lib:get_soft(Id);
               _ -> 0
           end,
    RF = {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
        IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsHome, AvatarBaseId, VipLev,
        TeamDunId, Soft
    },
    ver(Label, Flag, RF);
ver(Label = role_friend, Flag,
        {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
            IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsHome, AvatarBaseId, VipLev,
            TeamDunId, Soft
        }
) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    RF = {role_friend, Id, Name, GName, Gid, Sex, Career, FaceId, Lev, Power, LoginTime, LoginoutTime,
        IsOnline, MainPartnerId, PartnerBid, PartnerLev, PartnerStar, IsHome, AvatarBaseId, VipLev,
        TeamDunId, Soft, FaceUpdateTime, FaceFile
    },
    ver(Label, Flag, RF);
ver(role_friend, Flag, RF = #role_friend{}) ->
    {ok, Flag, RF#role_friend{is_online = ?false}};

ver(role_friend_cross, Flag, RF) ->
    case ver(role_friend, Flag, RF) of
        {ok, _Flag, NewRF = #role_friend{id = Rid}} ->
            case sys_lib:is_local(Rid) of
                true -> %% 合服成了本服角色
                    put(del_object_list, [NewRF | get(del_object_list)]),
                    case ets:member(role_friend, Rid) of
                        true ->
                            skip;
                        _ ->
                            ?INFO("~w删掉跨服后没有本服的好友结构", [Rid]),
                            {new_tab, role_friend, NewRF}
                    end;
                _ ->
                    {ok, Flag, NewRF}
            end;
        _ ->
            skip
    end;

ver(friends, Flag, F = #friend{}) ->
    {ok, Flag, F}.
