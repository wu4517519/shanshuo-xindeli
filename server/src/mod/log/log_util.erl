%%----------------------------------------------------
% 日志工具
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_util).
-export([
    role_to_map/2
    ,date_time/0
    ,date_time/1
    ,ipstr/1
    ,sex_name/1
    ,career_name/1
    ,account_name/1
]).
-include("common.hrl").
-include("role.hrl").
-include("link.hrl").
-include("login.hrl").
-include("vip.hrl").
-include("rank.hrl").

%% @doc 平台原始账号
account_name(Account) -> Account.

account_merge_group(Account, RegChannel) ->
    AccGroup = login_rpc:acc_group(RegChannel),
    <<Account/binary, "_", AccGroup/binary>>.

%% @doc 角色转换成日志格式
-spec role_to_map(#role{}, binary()) -> map().
role_to_map(#role{id = {Id, SrvId}, platform = Platform, zone_id = ZoneId, link = #link{ip = IP}, account = Account, reg_channel = RegChannel, channel = Channel, lev = Lev, name = Name, idfa = DeviceId, device_id = DeviceType, career = Career, sex = Sex, login = #login{log_login_time = LoginT}, m_vip = #m_vip{lev = VipLev}, getui_cid = GetuiCid, os_ver = OsVer, carrier_name = CarrierName, net_type = NetType, resolution = Resolution}, Type) ->
    #{
        "product_name" => ?GAME_NAME,
        "header_type" => Type,
        "platform_name" => Platform,
        "channel_name" => Channel,
        "gameserver_no" => ZoneId,
        "ip" => ipstr(IP),
        "date_time" => date_time(),
        %% "account_id" => account_merge_group(Account, RegChannel),
        "account_id" => Account,
        "account_name" => account_name(Account),
        "chr_id" => util:fbin("~w_~s", [Id, SrvId]),
        "chr_name" => Name,
        "chr_level" => Lev,
        "chr_level_vip" => VipLev,
        "career" => career_name(Career),
        "gender" => sex_name(Sex),
        "device_id" => DeviceId,
        "device_type" => DeviceType,
        "device_key" => GetuiCid,
        "os" => OsVer,
        "carrier" => CarrierName,
        "net_type" => NetType,
        "resolution" => Resolution,
        "session_id" => util:fbin("~w_~s_~w_~w", [Id, SrvId, LoginT, util:get(login_idx,1)]),
        "version" => list_to_binary(sys_env:get(version))
    };
role_to_map(#rank_rc{id = {Id, SrvId}, name = Name, lev = Lev, vip_lev = VipLev, look_id = Career, sex = Sex}, Type) ->
    #{
        "product_name" => ?GAME_NAME,
        "header_type" => Type,
        "platform_name" => ?l2b(sys_env:get(platform)),
        "channel_name" => <<"--">>,
        "gameserver_no" => game_lib:get_sid(SrvId),
        "ip" => <<>>,
        "date_time" => date_time(),
        "account_id" => <<"--">>,
        "account_name" => <<"--">>,
        "chr_id" => util:fbin("~w_~s", [Id, SrvId]),
        "chr_name" => Name,
        "chr_level" => Lev,
        "chr_level_vip" => VipLev,
        "career" => career_name(Career),
        "gender" => sex_name(Sex),
        "device_id" => <<>>,
        "device_type" => <<>>,
        "device_key" => <<>>,
        "os" => <<>>,
        "carrier" => <<>>,
        "net_type" => <<>>,
        "resolution" => <<>>,
        "session_id" => util:fbin("~w_~s_~w", [Id, SrvId, date:unixtime()])
    };
role_to_map(#{id := Id, srv_id := SrvId, name := Name}, Type) ->
    #{
        "product_name" => ?GAME_NAME,
        "header_type" => Type,
        "platform_name" => ?l2b(sys_env:get(platform)),
        "channel_name" => <<"--">>,
        "gameserver_no" => game_lib:get_sid(SrvId),
        "ip" => <<>>,
        "date_time" => date_time(),
        "account_id" => <<"--">>,
        "account_name" => <<"--">>,
        "chr_id" => util:fbin("~w_~s", [Id, SrvId]),
        "chr_name" => Name,
        "chr_level" => 1,
        "chr_level_vip" => 0,
        "career" => <<"--">>,
        "gender" => <<"--">>,
        "device_id" => <<>>,
        "device_type" => <<>>,
        "device_key" => <<>>,
        "os" => <<>>,
        "carrier" => <<>>,
        "net_type" => <<>>,
        "resolution" => <<>>,
        "session_id" => util:fbin("~w_~s_~w", [Id, SrvId, date:unixtime()]),
        "version" => list_to_binary(sys_env:get(version))
    }.

%% @doc 获取日志时间
-spec date_time() -> bitstring().
date_time() ->
    date_time({erlang:date(), erlang:time()}).
date_time({{Y,M,D},{H,Min,S}}) ->
    util:fbin("~w-~2.10.0B-~2.10.0B ~2.10.0B:~2.10.0B:~2.10.0B", [Y, M, D, H, Min, S]).

%% @doc 日志IP处理
ipstr({IP1,IP2,IP3,IP4}) -> util:fbin("~w.~w.~w.~w", [IP1, IP2, IP3, IP4]).

%% 性别转换
sex_name(?sex_female) -> <<"女"/utf8>>;
sex_name(?sex_male) -> <<"男"/utf8>>;
sex_name(_) -> <<"无"/utf8>>.

%% 职业名
career_name(_) -> <<"召唤师"/utf8>>.
