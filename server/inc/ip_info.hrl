%%----------------------------------------------------
%% IP管理相关数据结构
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-record(ip_info, {
        %% IP地址
        ip                      :: undefined | tuple()
        %% 当前已建立的连接数
        ,connected = 0          :: reset | non_neg_integer()
        %% 允许的最大连接数，-1表示连接无上限
        ,max_conn = -1          :: integer()
        %% 总接入次数
        ,conn_times = 0         :: pos_integer()
    }
).
