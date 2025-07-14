%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 个性设置
%%% @end
%%% Created : 15 Sep 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(profile).

%% APIs
-export([
         login/1
        ,add/2
        ,add/3
        ,add/4
        ,apply_add/2
        ,make_profile_add/3
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("log.hrl").
-include("avatar.hrl").
-include("say.hrl").
-include("honor.hrl").
-include("profile.hrl").

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 登录
-spec login(#role{}) -> #role{}.
login(Role = #role{id = RoleId}) ->
    {ok, AvatarRole} = avatar:login(Role),
    {ok, SayRole} = say_frame:login(AvatarRole),
    {ok, LoginRole} = honor:login(SayRole),
    case profile_mgr:lookup(RoleId) of
        {ok, #profile_reward{add_list = AddList}} ->
            {ok, NewRole} = apply_add(LoginRole, AddList),
            NewRole;
        _ -> LoginRole
    end.

%% @doc 异步添加
-spec apply_add(#role{}, InfoL :: [#profile_add{}]) -> {ok, #role{}}.
apply_add(Role, []) -> {ok, Role};
apply_add(Role, InfoL) ->
    {ok, LoginRole, Opts, AddKeys} = add_profile(Role, InfoL, #{}, []),
    profile_mgr:async_del(LoginRole, AddKeys),
    SyncRole = sync(LoginRole, Opts),
    NewRole = profile_attr:update(SyncRole),
    {ok, NewRole}.

%% @doc 添加个性设置：头像框、聊天框、称号
-spec add(#role{}, Add :: #profile_add{} | [#profile_add{}]) -> {ok, #role{}} | {false, binary()}.
add(Role, []) -> {ok, Role};
add(Role = #role{}, Add) ->
    case add_profile(Role, Add, #{}) of
        {ok, NRole, Opt} ->
            SyncRole = sync(NRole, Opt),
            NewRole = profile_attr:update(SyncRole),
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end.

-spec add(#role{}, Bid :: integer(), Mod :: atom()) -> {ok, #role{}} | {false, binary()}.
add(Role, Mod, Bid) ->
    add(Role, Mod, Bid, #{}).

-spec add(#role{}, Bid :: integer(), Mod :: atom(), Ext :: map()) -> {ok, #role{}} | {false, binary()}.
add(Role, Mod, Bid, Ext) ->
    add(Role, make_profile_add(Mod, Bid, Ext)).

%% @doc 生成个性设置添加格式
-spec make_profile_add(Mod :: atom(), Bid :: integer(), Ext :: map()) -> #profile_add{}.
make_profile_add(Mod, Bid, Ext) ->
    Key = make_key(Mod, Bid, Ext),
    #profile_add{key = Key, id = Bid, mod = Mod, ext = Ext}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 添加个性设置
add_profile(Role, [], Opt, AddKeys) ->
    {ok, Role, Opt, AddKeys};
add_profile(Role, [Info = #profile_add{key = Key} | Rest], Opt, AddKeys) ->
    case add_profile(Role, Info, Opt) of
        {ok, NewRole, NOpt} ->
            add_profile(Rest, NewRole, NOpt, [Key | AddKeys]);
        _ ->
            add_profile(Rest, Role, Opt, [Key | AddKeys])
    end.
add_profile(Role, [], Opt) ->
    {ok, Role, Opt};
add_profile(Role, [Info | Rest], Opt) ->
    case add_profile(Role, Info, Opt) of
        {ok, NewRole, NOpt} ->
            add_profile(NewRole, Rest, NOpt);
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?ERR("[~ts]激活失败Info:~w, Err:~w", [Role#role.name, Info, Err]),
            {false, ?T("激活失败")}
    end;
add_profile(Role, Add = #profile_add{id = Bid, mod = avatar}, Opt) ->
    case avatar_data:get(Bid) of
        Data = #avatar_frame_data{} ->
            case avatar:make_avatar(Role, Add, Data, Opt) of
                {ok, NFrame, RplFrame} ->
                    NRole = avatar:update(Role, NFrame, RplFrame),
                    avatar:log(NRole, Role, NFrame, RplFrame),
                    {ok, NRole, Opt#{update_avatar => true}};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的头像框Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的头像框")}
    end;
add_profile(Role, Add = #profile_add{id = Bid, mod = say_frame}, Opt) ->
    case say_data:get(Bid) of
        Data = #say_frame_data{} ->
            case say_frame:make_say_frame(Role, Add, Data, Opt) of
                {ok, NFrame, RplFrame} ->
                    NRole = say_frame:update(Role, NFrame, RplFrame),
                    say_frame:log(NRole, Role, NFrame, RplFrame),
                    {ok, NRole, Opt#{update_say_frame => true}};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的聊天框Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的聊天框")}
    end;
add_profile(Role, Add = #profile_add{id = Bid, mod = honor}, Opt) ->
    case honor_data:get(Bid) of
        Data = #honor_data{} ->
            case honor:make_honor(Role, Add, Data, Opt) of
                {ok, NFrame, RplFrame} ->
                    NRole = honor:update(Role, NFrame, RplFrame),
                    honor:log(NRole, Role, NFrame, RplFrame),
                    {ok, NRole, Opt#{update_honor => true}};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            ?ERR("[~ts]更新未配置的称号Bid:~w", [Role#role.name, Bid]),
            {false, ?T("不存在的称号")}
    end;
add_profile(Role, Add, Opt) ->
    ?ERR("[~ts]更新未知的个性设置Add:~w, Opt:~w", [Role#role.name, Add, Opt]),
    {false, ?T("不可使用未处理的个性设置")}.

%% @doc 同步个性化变化
sync(Role, Opt) ->
    AvatarRole = case maps:get(update_avatar, Opt, false) of
                     true ->
                         avatar:sync(Role),
                         avatar:set_timer(Role);
                     false -> Role
                 end,
    SayRole = case maps:get(update_say_frame, Opt, false) of
                  true ->
                      say_frame:set_timer(AvatarRole);
                  false -> AvatarRole
              end,
    NewRole = case maps:get(update_honor, Opt, false) of
                  true ->
                      honor:set_timer(SayRole);
                  false -> SayRole
              end,
    NewRole.

%% @doc 生成个性奖励key
make_key(Mod, Bid, _Ext) -> {Mod, Bid}.
