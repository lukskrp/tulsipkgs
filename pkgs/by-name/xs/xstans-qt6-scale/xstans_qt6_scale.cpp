/* SPDX-License-Identifier: LGPL-2.1-or-later
 *
 * Zero-xstans-build-dependency Qt 6 QGenericPlugin bridging XSTANS-DISPLAY v1.0
 * per-monitor 1/120 fractional scaling into Qt 6 (QHighDpiScaling).
 *
 * Loaded via QT_QPA_GENERIC_PLUGINS=xstansscale without altering
 * QT_QPA_PLATFORMTHEME and completely inert on XLibre/Xorg/Wayland sessions.
 */
#include <QAbstractNativeEventFilter>
#include <QCoreApplication>
#include <QGenericPlugin>
#include <QGuiApplication>
#include <QScreen>
#include <QString>
#include <QtGui/private/qhighdpiscaling_p.h>

#include <xcb/xcb.h>
#include <xcb/xcbext.h>

#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <sys/uio.h>
#include <vector>

namespace {

constexpr const char kExtName[] = "XSTANS-DISPLAY";
constexpr uint8_t kOpListOutputs = 1u;
constexpr uint8_t kOpSelectInput = 6u;
constexpr uint32_t kScaleDenom = 120u;
constexpr uint32_t kScaleMin = 60u;
constexpr uint32_t kScaleMax = 480u;

struct XstansOutputWire {
    uint32_t output_id;
    int32_t  logical_x;
    int32_t  logical_y;
    uint32_t logical_width;
    uint32_t logical_height;
    uint32_t physical_width;
    uint32_t physical_height;
    uint32_t scale_120;
    uint32_t flags;
    uint8_t  primaries;
    uint8_t  transfer;
    uint8_t  tonemap;
    uint8_t  pad0;
    uint32_t max_luminance_nits_x100;
    char     connector_name[20];
};
static_assert(sizeof(XstansOutputWire) == 64, "XSTANS-DISPLAY OutputWire size mismatch");

struct XstansListOutputsReplyHeader {
    uint8_t  response_type;
    uint8_t  pad0;
    uint16_t sequence;
    uint32_t length;
    uint32_t num_outputs;
    uint32_t pad[5];
};
static_assert(sizeof(XstansListOutputsReplyHeader) == 32, "ListOutputsReply header mismatch");

class XstansScaleBridge final : public QObject, public QAbstractNativeEventFilter {
public:
    XstansScaleBridge(xcb_connection_t *conn,
                      uint8_t majorOpcode,
                      uint8_t eventBase,
                      QObject *parent = nullptr)
        : QObject(parent)
        , m_conn(conn)
        , m_majorOpcode(majorOpcode)
        , m_eventBase(eventBase)
    {
        subscribeEvents();
        syncOutputs();
        if (auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance())) {
            app->installNativeEventFilter(this);
            m_filterInstalled = true;
            connect(app, &QCoreApplication::aboutToQuit, this, [this]() {
                if (m_filterInstalled) {
                    if (auto *a = QCoreApplication::instance())
                        a->removeNativeEventFilter(this);
                    m_filterInstalled = false;
                }
            });
            connect(app, &QGuiApplication::screenAdded, this, [this](QScreen *) {
                syncOutputs();
            });
        }
    }

    ~XstansScaleBridge() override
    {
        if (m_filterInstalled && !QCoreApplication::closingDown()) {
            if (auto *app = QCoreApplication::instance())
                app->removeNativeEventFilter(this);
            m_filterInstalled = false;
        }
    }

    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *) override
    {
        if (eventType != "xcb_generic_event_t" || !message)
            return false;
        const auto *ev = static_cast<const xcb_generic_event_t *>(message);
        const uint8_t rt = ev->response_type & 0x7fu;
        if (rt == m_eventBase) {
            syncOutputs();
        }
        return false;
    }

private:
    void subscribeEvents()
    {
        if (!m_conn)
            return;
        struct SelectInputReq {
            uint8_t  major_opcode;
            uint8_t  minor_opcode;
            uint16_t length;
            uint8_t  enable;
            uint8_t  pad0;
            uint16_t pad1;
        } req = { m_majorOpcode, kOpSelectInput, 2, 1, 0, 0 };

        xcb_protocol_request_t xpr{};
        xpr.count = 1;
        xpr.ext = nullptr;
        xpr.opcode = m_majorOpcode;
        xpr.isvoid = 1;

        struct iovec iov[3];
        std::memset(iov, 0, sizeof(iov));
        iov[2].iov_base = &req;
        iov[2].iov_len = sizeof(req);

        xcb_send_request(m_conn, 0, iov + 2, &xpr);
        xcb_flush(m_conn);
    }

    std::vector<XstansOutputWire> queryOutputs() const
    {
        std::vector<XstansOutputWire> result;
        if (!m_conn)
            return result;

        struct ListOutputsReq {
            uint8_t  major_opcode;
            uint8_t  minor_opcode;
            uint16_t length;
        } req = { m_majorOpcode, kOpListOutputs, 1 };

        xcb_protocol_request_t xpr{};
        xpr.count = 1;
        xpr.ext = nullptr;
        xpr.opcode = m_majorOpcode;
        xpr.isvoid = 0;

        struct iovec iov[3];
        std::memset(iov, 0, sizeof(iov));
        iov[2].iov_base = &req;
        iov[2].iov_len = sizeof(req);

        const unsigned int seq = xcb_send_request(m_conn, XCB_REQUEST_CHECKED, iov + 2, &xpr);
        xcb_generic_error_t *err = nullptr;
        void *raw = xcb_wait_for_reply(m_conn, seq, &err);
        if (err) {
            std::free(err);
            std::free(raw);
            return result;
        }
        if (!raw)
            return result;

        const auto *hdr = static_cast<const XstansListOutputsReplyHeader *>(raw);
        const uint32_t count = hdr->num_outputs;
        const size_t replyBytes = static_cast<size_t>(hdr->length) * 4u;
        const size_t expectedBytes = static_cast<size_t>(count) * sizeof(XstansOutputWire);

        if (count > 0 && count <= 64u && expectedBytes <= replyBytes) {
            result.resize(count);
            const auto *wire = reinterpret_cast<const uint8_t *>(raw) + sizeof(*hdr);
            std::memcpy(result.data(), wire, expectedBytes);
        }
        std::free(raw);
        return result;
    }

    void syncOutputs()
    {
        const auto outputs = queryOutputs();
        if (outputs.empty())
            return;

        const auto screens = QGuiApplication::screens();
        if (screens.isEmpty())
            return;

        bool changed = false;
        for (QScreen *scr : screens) {
            if (!scr)
                continue;
            const QString sname = scr->name();
            const XstansOutputWire *matched = nullptr;

            for (const auto &out : outputs) {
                const QString oname = QString::fromLatin1(
                    out.connector_name,
                    static_cast<qsizetype>(strnlen(out.connector_name, sizeof(out.connector_name))));
                if (!oname.isEmpty() && oname == sname) {
                    matched = &out;
                    break;
                }
            }
            if (!matched && screens.size() == 1 && outputs.size() == 1) {
                matched = &outputs[0];
            }
            if (!matched)
                continue;

            const uint32_t s120 = matched->scale_120;
            if (s120 < kScaleMin || s120 > kScaleMax)
                continue;

            const double factor = static_cast<double>(s120) / static_cast<double>(kScaleDenom);
            if (std::fabs(scr->devicePixelRatio() - factor) > 1e-3) {
                QHighDpiScaling::setScreenFactor(scr, factor);
                changed = true;
            }
        }

        if (changed) {
            QHighDpiScaling::updateHighDpiScaling();
        }
    }

    xcb_connection_t *m_conn = nullptr;
    uint8_t m_majorOpcode = 0;
    uint8_t m_eventBase = 0;
    bool m_filterInstalled = false;
};

} // namespace

class XstansScalePlugin final : public QGenericPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "xstansscale.json")

public:
    explicit XstansScalePlugin(QObject *parent = nullptr)
        : QGenericPlugin(parent)
    {
    }

    QObject *create(const QString &key, const QString &) override
    {
        if (key.compare(QStringLiteral("xstansscale"), Qt::CaseInsensitive) != 0)
            return nullptr;

        auto *app = qobject_cast<QGuiApplication *>(QCoreApplication::instance());
        if (!app)
            return nullptr;

        auto *x11 = app->nativeInterface<QNativeInterface::QX11Application>();
        if (!x11)
            return nullptr;

        xcb_connection_t *conn = x11->connection();
        if (!conn)
            return nullptr;

        xcb_query_extension_cookie_t cookie =
            xcb_query_extension(conn, static_cast<uint16_t>(sizeof(kExtName) - 1u), kExtName);
        xcb_query_extension_reply_t *rep = xcb_query_extension_reply(conn, cookie, nullptr);
        if (!rep)
            return nullptr;

        const bool present = rep->present != 0;
        const uint8_t opcode = rep->major_opcode;
        const uint8_t evBase = rep->first_event;
        std::free(rep);

        if (!present)
            return nullptr;

        return new XstansScaleBridge(conn, opcode, evBase, nullptr);
    }
};

#include "xstans_qt6_scale.moc"
