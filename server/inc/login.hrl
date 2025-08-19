%%----------------------------------------------------
%% 登录数据结构
%% @author cayleung@gmail.com
%%----------------------------------------------------

%% 登录数据结构
-record(login, {
      login_time = 0          %% 登入时间
    , logout_time = 0        %% 登出时间
    , prev_logout_time = 0   %% 前次登出时间
    , prev_login_time = 0    %% 前次登录时间
    , log_login_time = 0     %% 登录日志中用的登入时间（游戏中不能用
}
).
